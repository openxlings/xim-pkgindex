#!/usr/bin/env python3
"""Put verified build assets on a review-only GitHub draft release.

    publish_draft_release.py --assets DIR --repo xlings-res/llvm-dev
        --tag review-llvm-dev-23.1.3 --version 23.1.3 [--body TEXT]

Used by the reusable native packaging workflow (`.github/workflows/res-build-native.yml`).
The release tag must start with `review-` and must not be the final version tag, so this
script can never touch a published release or change `latest`. Uploads are add-only:
gitany keeps an existing asset with the same bytes and refuses a differing one.
The script reads every uploaded asset's digest back from the release API and compares it
with the local `.sha256` sidecar. Exit 0 clean, 1 failure, 2 usage.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
import re
import subprocess
import sys
import tempfile
import time
from pathlib import Path


class GitanyFailure(RuntimeError):
    pass


def gitany_bin() -> str:
    return os.environ.get("GITANY", "gitany")


TOKEN_RX = re.compile(r"(gh[pousr]_[A-Za-z0-9]{20,}|github_pat_[A-Za-z0-9_]{20,}|"
                      r"glpat-[A-Za-z0-9_-]{20,}|Bearer\s+\S+)")


def failure_detail(stderr: str) -> str:
    """The last non-empty stderr line of gitany, one line, token-shaped text removed."""
    lines = [ln.strip() for ln in (stderr or "").splitlines() if ln.strip()]
    return TOKEN_RX.sub("<redacted>", lines[-1])[:300] if lines else ""


def run_gitany(args: list[str], *, check: bool = True) -> subprocess.CompletedProcess[str]:
    cmd = [gitany_bin(), "--json", *args]
    done = subprocess.run(cmd, text=True, capture_output=True, timeout=3600)
    if check and done.returncode != 0:
        detail = failure_detail(done.stderr)
        raise GitanyFailure(f"gitany {' '.join(args[:5])} failed (rc={done.returncode})"
                            + (f": {detail}" if detail else ""))
    return done


def diagnose(repo: str, tag: str) -> list[str]:
    """What the credential sees when a draft cannot be found: names and flags only."""
    lines: list[str] = []
    ver = subprocess.run([gitany_bin(), "--version"], text=True, capture_output=True, timeout=60)
    lines.append("gitany " + (ver.stdout.strip() or "?"))
    done = run_gitany(["-R", f"github.com/{repo}", "release", "list"], check=False)
    data = parse_json(done.stdout)
    rows = (data or {}).get("data") if isinstance(data, dict) else None
    if not isinstance(rows, list):
        lines.append(f"release list failed (rc={done.returncode}): {failure_detail(done.stderr)}")
        return lines
    lines.append(f"release list: {len(rows)} visible, {sum(1 for r in rows if r.get('draft'))} draft")
    for r in rows:
        if tag in (r.get("tag"), r.get("name")):
            lines.append(f"  match: tag={r.get('tag')} name={r.get('name')} draft={r.get('draft')}")
    return lines


def parse_json(text: str):
    if not text.strip():
        return None
    try:
        return json.loads(text)
    except json.JSONDecodeError:
        return None


def find_assets(directory: Path) -> list[Path]:
    files = [p for p in sorted(directory.rglob("*")) if p.is_file()]
    assets = [p for p in files if p.name.endswith((".tar.gz", ".zip"))]
    if not assets:
        raise ValueError("no .tar.gz or .zip archives found")
    for a in assets:
        sidecar = a.with_name(a.name + ".sha256")
        if not sidecar.is_file():
            raise ValueError(f"{a.name} has no .sha256 sidecar")
        fields = sidecar.read_text(encoding="utf-8").split()
        if len(fields) < 2:
            raise ValueError(f"{a.name}.sha256 is malformed")
        h = hashlib.sha256()
        with a.open("rb") as f:
            for chunk in iter(lambda: f.read(1024 * 1024), b""):
                h.update(chunk)
        if h.hexdigest() != fields[0]:
            raise ValueError(f"{a.name} does not match its sidecar")
    sidecars = [p for p in files if p.name.endswith(".sha256")]
    return assets + sidecars


def api_digest(asset: dict) -> str:
    return str(asset.get("digest") or "").removeprefix("sha256:")


def list_releases(target: str) -> list[dict]:
    done = run_gitany(["-R", target, "release", "list", "-L", "0"])
    payload = parse_json(done.stdout) or {}
    rows = payload.get("data") if isinstance(payload, dict) else payload
    if not isinstance(rows, list):
        raise GitanyFailure("release list returned no list")
    return [r for r in rows if isinstance(r, dict)]


def find_draft(target: str, review_tag: str) -> dict | None:
    """The draft named `review_tag`, by NAME.

    GitHub rewrites the tag of a draft whose tag does not exist yet to
    `untagged-<hash>` (the API answers `tag_name: untagged-...`), so a lookup by the
    review tag can never find it again: every run created another draft and an
    upload could not resolve the release. The name stays what we gave it. The
    draft's real `tag` is what every later `-T` must carry.

    Refuses when a published release already uses the review tag, and when the name
    is ambiguous (two drafts)."""
    rows = list_releases(target)
    published = [r for r in rows if not r.get("draft")
                 and review_tag in (r.get("tag"), r.get("name"))]
    if published:
        raise GitanyFailure("a published release already uses the review tag; refusing")
    drafts = [r for r in rows if r.get("draft")
              and review_tag in (r.get("name"), r.get("tag"))]
    if len(drafts) > 1:
        raise GitanyFailure(f"{len(drafts)} draft releases are named {review_tag}: delete "
                            "the duplicates (a draft is deleted by its id through the API)")
    return drafts[0] if drafts else None


def wait_for_draft(target: str, review_tag: str, *, tries: int = 10,
                   delay: float = 3.0) -> dict:
    """A draft that was just created is listed a moment later, not at once."""
    for attempt in range(tries):
        found = find_draft(target, review_tag)
        if found is not None:
            return found
        if attempt + 1 < tries:
            time.sleep(delay)
    raise GitanyFailure(f"the draft {review_tag} is not listed after creating it")


def verify_uploaded(repo: str, tag: str, local: dict[str, str]) -> None:
    done = run_gitany(["-R", f"github.com/{repo}", "asset", "list", "-T", tag, "-L", "0"])
    payload = parse_json(done.stdout) or {}
    listed = payload.get("data") if isinstance(payload, dict) else payload
    if not isinstance(listed, list):
        raise GitanyFailure("asset list returned no list")
    by_name = {a.get("name"): a for a in listed if isinstance(a, dict)}
    for name, digest in local.items():
        if name not in by_name:
            raise GitanyFailure(f"uploaded asset missing from release: {name}")
        remote = api_digest(by_name[name])
        if not remote:
            # Some APIs omit a digest: read the bytes back.
            with tempfile.TemporaryDirectory() as tmp:
                out = Path(tmp) / name
                run_gitany(["-R", f"github.com/{repo}", "asset", "download", name,
                            "-T", tag, "-o", str(out)])
                h = hashlib.sha256()
                with out.open("rb") as f:
                    for chunk in iter(lambda: f.read(1024 * 1024), b""):
                        h.update(chunk)
                remote = h.hexdigest()
        if remote != digest:
            raise GitanyFailure(f"uploaded asset digest differs: {name}")


def main(argv: list[str]) -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--assets", required=True, type=Path)
    ap.add_argument("--repo", required=True, help="owner/name under github.com")
    ap.add_argument("--tag", required=True)
    ap.add_argument("--version", required=True)
    ap.add_argument("--body", default="")
    args = ap.parse_args(argv)

    if args.tag == args.version or not args.tag.startswith("review-"):
        print("draft tag must start with review- and must not be the final version tag",
              file=sys.stderr)
        return 2
    if "/" not in args.repo:
        print("--repo must be owner/name", file=sys.stderr)
        return 2
    try:
        files = find_assets(args.assets)
        local = {}
        for p in files:
            h = hashlib.sha256()
            with p.open("rb") as f:
                for chunk in iter(lambda: f.read(1024 * 1024), b""):
                    h.update(chunk)
            local[p.name] = h.hexdigest()
        target = f"github.com/{args.repo}"
        run_line = ""
        if os.environ.get("GITHUB_SERVER_URL") and os.environ.get("GITHUB_REPOSITORY") and os.environ.get("GITHUB_RUN_ID"):
            run_line = (f"Run: `{os.environ['GITHUB_SERVER_URL']}/"
                        f"{os.environ['GITHUB_REPOSITORY']}/actions/runs/"
                        f"{os.environ['GITHUB_RUN_ID']}`\n")
        body = args.body.strip() or (
            f"Review-only draft for `{args.repo}` version {args.version}.\n\n"
            f"Commit: `{os.environ.get('GITHUB_SHA', 'unknown')}`\n"
            + run_line +
            "Assets are not published until review and both-host read-back."
        )
        existing = find_draft(target, args.tag)
        if existing is None:
            run_gitany(["-R", target, "release", "create", args.tag, "--draft", "true",
                        "-n", args.tag, "-b", body, "--target", "main"])
            existing = wait_for_draft(target, args.tag)
        else:
            # Only the body moves; the name and the tag stay what they are.
            run_gitany(["-R", target, "release", "edit", str(existing.get("tag")), "-b", body])
            existing = wait_for_draft(target, args.tag)
        api_tag = str(existing.get("tag") or "")
        if not api_tag:
            raise GitanyFailure("the draft has no tag to address it by")
        for p in files:
            run_gitany(["-R", target, "asset", "upload", str(p), "-T", api_tag])
        verify_uploaded(args.repo, api_tag, local)
        for name, digest in sorted(local.items()):
            print(f"draft-asset {name} {digest}")
        return 0
    except (ValueError, GitanyFailure, OSError, subprocess.SubprocessError) as exc:
        print(f"publish-draft: FAIL: {exc}", file=sys.stderr)
        if isinstance(exc, GitanyFailure):
            try:
                for line in diagnose(args.repo, args.tag):
                    print(f"publish-draft: diagnose: {line}", file=sys.stderr)
            except (OSError, subprocess.SubprocessError, GitanyFailure):
                pass
        return 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
