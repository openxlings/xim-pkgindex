#!/usr/bin/env python3
"""List the packages a mirror tracking issue still holds.

The tracking issue is the only state for the manual mirror batch (see
tools/xpkg_mirror_queue.py). This tool turns that hidden JSON block into the
exact package list `mirror-provision` / `mirror-publish` accept, optionally
validating each recipe still declares ci = { mirror = true }.
"""
from __future__ import annotations

import argparse
import json
import subprocess
import sys
from pathlib import Path

try:
    from xpkg_mirror_queue import declares_mirror, read_pending
except ImportError:  # imported as tools.mirror_backlog
    from tools.xpkg_mirror_queue import declares_mirror, read_pending


def body_from_issue(repo: str, issue: int) -> str:
    """The issue's text, through gitany (GITANY_TOKEN_GITHUB, or --anonymous for a public one)."""
    done = subprocess.run(
        ["gitany", "--json", "-R", repo if repo.count("/") >= 2 else f"github.com/{repo}", "issue", "get", str(issue)],
        text=True, capture_output=True, check=False, timeout=300,
    )
    if done.returncode != 0:
        try:
            error = json.loads(done.stdout).get("error") or {}
        except json.JSONDecodeError:
            error = {}
        raise SystemExit(f"cannot read issue {issue}: kind={error.get('kind')} exit={done.returncode}")
    return (json.loads(done.stdout).get("data") or {}).get("body") or ""


def report(pending: dict[str, dict], workspace: Path, validate: bool) -> dict:
    names = sorted(pending)
    valid = names
    invalid: list[dict[str, str]] = []
    if validate:
        valid = []
        for name in names:
            if declares_mirror(workspace, name):
                valid.append(name)
            else:
                invalid.append({"package": name, "reason": "does not declare ci = { mirror = true }"})
    return {
        "pending": len(names),
        "packages": valid,
        "invalid": invalid,
        "command": " ".join(valid),
    }


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--issue", type=int, default=1293)
    parser.add_argument("--repo", default="openxlings/xim-pkgindex")
    parser.add_argument("--body-file", type=Path)
    parser.add_argument("--workspace", type=Path, default=Path("."))
    parser.add_argument("--no-validate", action="store_true")
    parser.add_argument("--json", action="store_true")
    args = parser.parse_args(argv)
    body = args.body_file.read_text(encoding="utf-8") if args.body_file else body_from_issue(args.repo, args.issue)
    try:
        pending = read_pending(body)
    except SystemExit as exc:
        print(f"error: {exc}", file=sys.stderr)
        return 2
    result = report(pending, args.workspace, not args.no_validate)
    if args.json:
        print(json.dumps(result, indent=2, ensure_ascii=False))
    else:
        print(result["command"])
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
