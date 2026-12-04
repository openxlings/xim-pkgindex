#!/usr/bin/env python3
"""The one place this repository's tools call a platform: through `gitany`.

`gitany` owns the platform APIs (releases, assets, repositories, files, runs).
This module keeps four things in one place:

- a call that never puts a token in argv and is bounded in time: the program's
  own bounds (an idle read, `--timeout`) and an outer `timeout=` here;
- the error as a record: the program's `error.kind`, `error.exit` and
  `error.http`, with the message redacted, so a caller branches on a kind and
  writes only these fields to a public sink;
- the targets, always host-qualified (`github.com/owner/repo`);
- the mirror plan's shape.

Accounts come from the environment of the step that runs the tool
(`GITANY_TOKEN_GITHUB`, `GITANY_TOKEN_GITCODE`): nothing is registered.
"""

from __future__ import annotations

import hashlib
import json
import os
import subprocess
from dataclasses import dataclass
from pathlib import Path
from typing import Any

try:
    from redact import redact
except ImportError:  # imported as tools.gitany_client
    from tools.redact import redact

GITHUB = "github.com"
GITCODE = "gitcode.com"

# The outer bound of one call. gitany bounds each wait for the network itself
# (30 s idle) and, under CI, a call that moves no file (120 s); a transfer is
# bounded by its progress. This catches a process that never returns at all.
DEFAULT_TIMEOUT = 300
TRANSFER_TIMEOUT = 3600


class GitanyError(RuntimeError):
    """A failed call: the program's kind, exit code and HTTP status, a redacted message."""

    def __init__(self, message: str, *, returncode: int = 0, kind: str = "",
                 http: int | None = None):
        self.returncode = returncode
        self.kind = kind
        self.http = http
        super().__init__(redact(message, limit=600))

    def record(self) -> dict[str, Any]:
        """What may reach a log, an issue or an artifact: fields, never a remote body."""
        return {"kind": self.kind or "unknown", "exit": self.returncode, "http": self.http}


@dataclass
class Answer:
    returncode: int
    data: Any
    error: dict[str, Any]
    stdout: str
    stderr: str


def executable() -> str:
    return os.environ.get("GITANY", "gitany")


def target(host: str, repo: str) -> str:
    """`host/owner/repo`: a bare `owner/repo` is resolved against a default account."""
    return f"{host}/{repo}"


def _run(args: list[str], *, check: bool = True, json_mode: bool = True,
         timeout: int = DEFAULT_TIMEOUT) -> Answer:
    cmd = [executable()]
    if os.environ.get("GITHUB_ACTIONS") == "true":
        cmd.append("--ci")
    if json_mode:
        cmd.append("--json")
    cmd.extend(args)
    try:
        done = subprocess.run(cmd, text=True, capture_output=True, timeout=timeout)
    except subprocess.TimeoutExpired as exc:
        raise GitanyError(f"gitany {' '.join(args[:3])} did not return in {timeout}s",
                          returncode=5, kind="timeout") from exc
    payload: dict[str, Any] | None = None
    if json_mode and done.stdout.strip():
        try:
            payload = json.loads(done.stdout)
        except json.JSONDecodeError:
            payload = None
    err = (payload or {}).get("error") or {}
    answer = Answer(done.returncode, (payload or {}).get("data"), err, done.stdout, done.stderr)
    if check and done.returncode != 0:
        raise GitanyError(
            err.get("message") or done.stderr.strip() or done.stdout.strip() or f"gitany exited {done.returncode}",
            returncode=done.returncode,
            kind=str(err.get("kind") or ""),
            http=err.get("http"),
        )
    return answer


def _not_found(answer: Answer) -> bool:
    return answer.returncode == 7 or answer.error.get("kind") == "not_found" or answer.error.get("http") == 404


def _raise(answer: Answer, what: str) -> None:
    raise GitanyError(answer.error.get("message") or answer.stderr.strip() or f"{what} exited {answer.returncode}",
                      returncode=answer.returncode, kind=str(answer.error.get("kind") or ""),
                      http=answer.error.get("http"))


# --- repositories ---------------------------------------------------------------------

def repo_exists(host: str, owner: str, name: str) -> bool:
    """True when the repository exists; a 404 is false, any other error raises."""
    answer = _run(["-R", target(host, f"{owner}/{name}"), "repo", "get"], check=False)
    if answer.returncode == 0:
        return True
    if _not_found(answer):
        return False
    _raise(answer, "repo get")
    return False


def repo_count(host: str, owner: str) -> int:
    """Number of projects the owner has on this platform."""
    answer = _run(["-R", target(host, f"{owner}/x"), "repo", "list", "--org", owner, "-L", "0"])
    if not isinstance(answer.data, list):
        _raise(answer, "repo list")
    return len(answer.data)


def repo_create(host: str, owner: str, name: str, description: str) -> None:
    _run(["-R", target(host, f"{owner}/{name}"), "repo", "create", name,
          "--org", owner, "-d", description, "--on-exists", "skip"])


# --- releases and assets ------------------------------------------------------------------

def release_create(host: str, repo: str, tag: str, name: str, body: str) -> None:
    """Ensured: an existing release is reported, never modified."""
    _run(["-R", target(host, repo), "release", "create", tag,
          "-n", name, "-b", body, "--on-exists", "skip", "--target", "main"])


def release_latest(host: str, repo: str, *, anonymous: bool = False) -> dict[str, Any]:
    """The platform's latest release (neither a draft nor a prerelease)."""
    args = ["-R", target(host, repo), "release", "get", "--latest"]
    if anonymous:
        args.append("--anonymous")
    return _run(args).data or {}


def asset_list(host: str, repo: str, tag: str) -> list[dict[str, Any]] | None:
    """Every asset of the release, however many pages; None when the release is absent."""
    answer = _run(["-R", target(host, repo), "asset", "list", "-T", tag, "-L", "0"], check=False)
    if answer.returncode == 0:
        return list(answer.data or [])
    if _not_found(answer):
        return None
    _raise(answer, "asset list")
    return None


def asset_delete(host: str, repo: str, tag: str, name: str) -> None:
    _run(["-R", target(host, repo), "asset", "delete", name, "-T", tag, "--yes"])


def asset_download(host: str, repo: str, tag: str, name: str, out: Path) -> None:
    _run(["-R", target(host, repo), "asset", "download", name, "-T", tag, "-o", str(out)],
         timeout=TRANSFER_TIMEOUT)


def asset_upload(host: str, repo: str, tag: str, files: list[Path]) -> list[dict[str, Any]]:
    """Ensured by digest: the same bytes are `unchanged`, other bytes are a conflict (8)."""
    answer = _run(["-R", target(host, repo), "asset", "upload", *map(str, files), "-T", tag],
                  timeout=TRANSFER_TIMEOUT)
    return list(answer.data or [])


def mirror(plan_path: Path, *, execute: bool, parallel: int = 2, verify: bool = False) -> list[dict[str, Any]]:
    """Run a plan; each step's record says `result`. gitany re-reads a mismatch a
    CDN may still serve, so a mismatch that reaches here is real."""
    args = ["mirror", "--plan", str(plan_path), "--parallel", str(parallel)]
    if verify:
        args.append("--verify")
    elif not execute:
        args.append("--dry-run")
    answer = _run(args, check=False, timeout=TRANSFER_TIMEOUT)
    data = answer.data or {}
    steps = list(data.get("steps") or []) if isinstance(data, dict) else list(data or [])
    if answer.returncode != 0:
        # the plan ran; its failed steps say what failed, each with its own kind
        failed = [st for st in steps if not st.get("ok", True)]
        if not failed:
            _raise(answer, "mirror")
        first = failed[0].get("error") or {}
        names = ", ".join(f"{st.get('op')} {st.get('file') or (st.get('target') or {}).get('tag', '')}: "
                          f"{(st.get('error') or {}).get('kind', '?')}" for st in failed)
        raise GitanyError(f"{len(failed)} of {len(steps)} plan steps failed ({names})",
                          returncode=answer.returncode, kind=str(first.get("kind") or ""), http=first.get("http"))
    return steps


# --- files of a repository ----------------------------------------------------------------

def file_get(host: str, repo: str, path: str, *, ref: str = "") -> dict[str, Any] | None:
    """`{sha, text, size}` of one file; None when it is absent."""
    args = ["-R", target(host, repo), "file", "get", path]
    if ref:
        args += ["--ref", ref]
    answer = _run(args, check=False)
    if answer.returncode == 0:
        return answer.data or {}
    if _not_found(answer):
        return None
    _raise(answer, "file get")
    return None


def file_put(host: str, repo: str, path: str, source: Path, message: str, *,
             expect_sha: str = "", branch: str = "") -> dict[str, Any]:
    """One commit of one file. Without `expect_sha` it only creates; with it, it
    replaces only while the file is at that sha (a later writer is a conflict, 8)."""
    args = ["-R", target(host, repo), "file", "put", path, "--from", str(source), "-m", message]
    if expect_sha:
        args += ["--expect-sha", expect_sha]
    if branch:
        args += ["--branch", branch]
    return _run(args).data or {}


# --- branches, runs, issues, workflows, the raw API -----------------------------------------

def run_download(host: str, repo: str, run_id: str, out_dir: Path, *, names: list[str] | None = None) -> list[dict[str, Any]]:
    args = ["-R", target(host, repo), "run", "download", str(run_id), "-D", str(out_dir)]
    for name in names or []:
        args += ["-n", name]
    return list(_run(args, timeout=TRANSFER_TIMEOUT).data or [])


def issue_list(host: str, repo: str, *, label: str = "", state: str = "open") -> list[dict[str, Any]]:
    args = ["-R", target(host, repo), "issue", "list", "--state", state, "-L", "0"]
    if label:
        args += ["--label", label]
    return list(_run(args).data or [])


def run_list(host: str, repo: str, *, workflow: str = "", branch: str = "", sha: str = "",
             event: str = "", limit: int = 100) -> list[dict[str, Any]]:
    """The runs, newest first. `status` is gitany's phase (queued, running, done);
    `conclusion` is the platform's word (success, failure, timed_out, ...; none while running)."""
    args = ["-R", target(host, repo), "run", "list", "-L", str(limit)]
    for flag, value in (("--workflow", workflow), ("--branch", branch), ("--sha", sha), ("--event", event)):
        if value:
            args += [flag, value]
    return list(_run(args).data or [])


def run_get(host: str, repo: str, run_id: str) -> dict[str, Any]:
    return _run(["-R", target(host, repo), "run", "view", str(run_id)]).data or {}


# gitany counts a cancel and a dispatch as destructive: off a terminal each needs --yes.

def run_cancel(host: str, repo: str, run_id: str) -> None:
    _run(["-R", target(host, repo), "run", "cancel", str(run_id), "--yes"])


def workflow_start(host: str, repo: str, workflow: str, ref: str, inputs: dict[str, str]) -> None:
    _run(["-R", target(host, repo), "workflow", "start", workflow, "--ref", ref, "--yes",
          *[f"{k}={v}" for k, v in inputs.items()]])


def branch_create(host: str, repo: str, name: str, ref: str) -> dict[str, Any]:
    """The branch `name` at `ref` (a full commit id is taken as it is)."""
    return _run(["-R", target(host, repo), "branch", "create", name, "--ref", ref]).data or {}


def api(host: str, repo: str, path: str) -> Any:
    """The platform's own JSON for a read no verb names; `{owner}` and `{repo}` are filled."""
    return _run(["-R", target(host, repo), "api", path]).data


# --- plans --------------------------------------------------------------------------------

def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1 << 20), b""):
            digest.update(chunk)
    return digest.hexdigest()


def git_blob_id(data: bytes) -> str:
    """The sha a platform states for a file of these bytes."""
    return hashlib.sha1(b"blob %d\0" % len(data) + data).hexdigest()


def plan_for(targets: list[tuple[str, str, str, dict[str, dict[str, str]]]]) -> list[dict[str, Any]]:
    """A plan that ensures each release, then uploads its files once it exists.

    `targets` is `(platform, owner/repo, tag, {name: {file, sha256}})`. The
    release entries come first, one step each, so a release's step index is its
    position; every asset entry waits for its release's step (`after`). Kept in
    this order, an `after` never equals the index of the entry that carries it,
    which gitany 2026.12.4.1 refuses as a step following itself.
    """
    releases, assets = [], []
    for position, (platform, repo, tag, files) in enumerate(targets):
        org, name = repo.split("/", 1)
        releases.append({"platform": platform, "org": org, "repo": name, "tag": tag, "assets": []})
        assets.append({"platform": platform, "org": org, "repo": name, "tag": tag, "after": position,
                       "assets": [{"file": Path(meta["file"]).name, "sha256": meta["sha256"], "path": meta["file"]}
                                  for meta in files.values()]})
    return releases + assets


def mirror_plan(manifest: dict[str, Any], github_repo: str, gitcode_repo: str | None) -> list[dict[str, Any]]:
    """Both platforms' entries for one package: the release ensured first, then
    every asset with its digest.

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
    tag = str(manifest["version"])
    targets = [("github", github_repo, tag, files)]
    if gitcode_repo:
        targets.append(("gitcode", gitcode_repo, tag, files))
    return plan_for(targets)
