#!/usr/bin/env python3
"""The small `gitany` adapter used by the mirror and index publishers.

`gitany` owns the platform API (releases, assets, repositories). This module
keeps three things in one place: a subprocess call that never prints a token,
the `repo get`/`create` mapping, and the mirror-plan shape. It is deliberately
not a general CLI wrapper.
"""

from __future__ import annotations

import hashlib
import json
import os
import subprocess
import time
from pathlib import Path
from typing import Any

try:
    from redact import redact
except ImportError:  # imported as tools.gitany_client
    from tools.redact import redact

GITHUB = "github.com"
GITCODE = "gitcode.com"


class GitanyError(RuntimeError):
    def __init__(self, message: str, *, returncode: int = 0, kind: str = "",
                 http: int | None = None):
        self.returncode = returncode
        self.kind = kind
        self.http = http
        super().__init__(redact(message, limit=600))


def executable() -> str:
    return os.environ.get("GITANY", "gitany")


def _run(args: list[str], *, check: bool = True, json_mode: bool = True):
    cmd = [executable()]
    if os.environ.get("GITHUB_ACTIONS") == "true":
        cmd.append("--ci")
    if json_mode:
        cmd.append("--json")
    cmd.extend(args)
    done = subprocess.run(cmd, text=True, capture_output=True)
    payload: dict[str, Any] | None = None
    if done.stdout.strip():
        try:
            payload = json.loads(done.stdout)
        except json.JSONDecodeError:
            payload = None
    if check and done.returncode != 0:
        err = (payload or {}).get("error") or {}
        message = err.get("message") or done.stderr.strip() or done.stdout.strip()
        raise GitanyError(
            message or f"gitany exited {done.returncode}",
            returncode=done.returncode,
            kind=str(err.get("kind") or ""),
            http=err.get("http"),
        )
    return done, payload


def repo_exists(host: str, owner: str, name: str) -> bool:
    """True when the repository exists; a 404 is false, any other error raises."""
    done, payload = _run(["-R", f"{host}/{owner}/{name}", "repo", "get"], check=False)
    if done.returncode == 0:
        return True
    err = (payload or {}).get("error") or {}
    if done.returncode == 7 or err.get("kind") == "not_found" or err.get("http") == 404:
        return False
    raise GitanyError(
        err.get("message") or done.stderr.strip() or f"repo get exited {done.returncode}",
        returncode=done.returncode,
        kind=str(err.get("kind") or ""),
        http=err.get("http"),
    )


def repo_count(host: str, owner: str) -> int:
    """Number of projects the owner has on this platform."""
    done, payload = _run(["-R", f"{host}/{owner}/x", "repo", "list", "--org", owner, "-L", "0"])
    data = (payload or {}).get("data")
    if done.returncode != 0 or not isinstance(data, list):
        err = (payload or {}).get("error") or {}
        raise GitanyError(
            err.get("message") or done.stderr.strip() or "repo list failed",
            returncode=done.returncode,
            kind=str(err.get("kind") or ""),
            http=err.get("http"),
        )
    return len(data)


def repo_create(host: str, owner: str, name: str, description: str) -> None:
    _run(["-R", f"{host}/{owner}/{name}", "repo", "create", name,
          "--org", owner, "-d", description, "--on-exists", "skip"])


def release_create(host: str, repo: str, tag: str, name: str, body: str) -> None:
    _run(["-R", f"{host}/{repo}", "release", "create", tag,
          "-n", name, "-b", body, "--on-exists", "skip", "--target", "main"])


def mirror(plan_path: Path, *, execute: bool, parallel: int = 2) -> None:
    args = ["mirror", "--plan", str(plan_path), "--parallel", str(parallel)]
    if not execute:
        args.append("--dry-run")
    try:
        _run(args, json_mode=False)
        return
    except GitanyError as exc:
        # GitHub can serve a just-uploaded asset from a stale CDN object. The
        # upload already happened; retry only verification, never re-upload.
        if not execute or exc.returncode != 6:
            raise
    plan = json.loads(plan_path.read_text(encoding="utf-8"))
    verify_path = plan_path.with_suffix(plan_path.suffix + ".verify")
    verify = []
    for entry in plan:
        copy = dict(entry)
        copy["assets"] = [{k: v for k, v in asset.items() if k != "path"}
                          for asset in entry.get("assets", [])]
        verify.append(copy)
    verify_path.write_text(json.dumps(verify, indent=2), encoding="utf-8")
    last: GitanyError | None = None
    for _ in range(5):
        time.sleep(5)
        try:
            _run(["mirror", "--plan", str(verify_path), "--parallel", str(parallel)], json_mode=False)
            return
        except GitanyError as exc:
            last = exc
    raise last or GitanyError("mirror verification did not complete")


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1 << 20), b""):
            digest.update(chunk)
    return digest.hexdigest()


def mirror_plan(manifest: dict[str, Any], github_repo: str, gitcode_repo: str | None) -> list[dict[str, Any]]:
    """Both platform entries for one package, with a digest for every asset.

    A path may appear under two arches; it is uploaded once. A sidecar is a
    normal release asset and needs its own digest (the digest of the sidecar
    file, not the payload it describes).
    """
    files: dict[str, dict[str, str]] = {}
    for asset in manifest.get("assets", []):
        for key in ("path", "sidecar_path"):
            raw = asset.get(key)
            if not raw:
                continue
            path = Path(str(raw))
            if not path.is_file():
                raise GitanyError(f"asset is missing: {path}")
            digest = str(asset.get("sha256")) if key == "path" else sha256_file(path)
            name = path.name
            if name in files and files[name]["sha256"] != digest:
                raise GitanyError(f"two different bytes use the asset name {name}")
            files[name] = {"file": str(path), "sha256": digest}
    if not files:
        raise GitanyError("manifest has no assets")
    entries = []
    targets = [("github", github_repo)]
    if gitcode_repo:
        targets.append(("gitcode", gitcode_repo))
    for platform, repo in targets:
        org, name = repo.split("/", 1)
        entries.append({
            "platform": platform,
            "org": org,
            "repo": name,
            "tag": str(manifest["version"]),
            "assets": [
                {"file": Path(meta["file"]).name,
                 "sha256": meta["sha256"],
                 "path": meta["file"]}
                for meta in files.values()
            ],
        })
    return entries
