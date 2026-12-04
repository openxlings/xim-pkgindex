#!/usr/bin/env python3
"""Whether the published index keeps up: an alarm that needs no secret.

Two facts, read from the public pointers (no token):

1. GitCode's pointer names another index version than GitHub's, and GitHub's
   is more than --max-lag-hours newer: CN users read a stale index.
2. GitHub's pointer was built from a commit that does not contain the newest
   commit on main touching the index's scope (ci-publication-scope.py INDEX),
   and that commit is older than --grace-minutes: the train did not publish it.
   A commit outside the scope does not publish and does not alarm.

Exit 1 with one line per fact when either holds; the scheduled workflow's
failure is the alarm.
"""

from __future__ import annotations

import argparse
import datetime as dt
import importlib.util
import json
import subprocess
import sys
import urllib.error
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
GITHUB_RAW = "https://raw.githubusercontent.com/{repo}/main/xim-index-pointers.json"
GITCODE_RAW = "https://raw.gitcode.com/{repo}/raw/main/xim-index-pointers.json"
# The same file through GitCode's API, anonymous. raw.gitcode.com answered 403
# "暂不支持预览" for about fifteen minutes after the pointer was rewritten
# (2026-12-04), while older commits and other files were served; a client falls
# back to the GLOBAL pointer then. The alarm reads the API instead and warns.
GITCODE_API = "https://api.gitcode.com/api/v5/repos/{repo}/raw/xim-index-pointers.json?ref=main"


def fetch(url: str, fallback: str = "") -> dict:
    try:
        with urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": "xim-pkgindex-freshness"}), timeout=60) as r:
            return json.loads(r.read())
    except urllib.error.HTTPError as exc:
        if not fallback:
            raise
        print(f"::warning title=index freshness::{url} answered {exc.code}; read through {fallback.split('?')[0]}")
        return fetch(fallback)


def when(stamp: str) -> dt.datetime:
    return dt.datetime.fromisoformat(stamp.replace("Z", "+00:00"))


def index_scope() -> list[str]:
    spec = importlib.util.spec_from_file_location("scope", ROOT / ".github/scripts/ci-publication-scope.py")
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return list(mod.INDEX)


def git(*args: str) -> str:
    return subprocess.run(["git", "-C", str(ROOT), *args], text=True, capture_output=True, check=True).stdout.strip()


def problems(github: dict, gitcode: dict | None, now: dt.datetime, max_lag: dt.timedelta,
             last_commit: tuple[str, dt.datetime] | None, contains, grace: dt.timedelta) -> list[str]:
    out = []
    gh = github["indexes"]["xim"]
    if gitcode is not None:
        cn = gitcode["indexes"].get("xim") or {}
        if cn.get("index_version") != gh.get("index_version"):
            lag = when(gh["generated_at"]) - when(cn.get("generated_at") or "1970-01-01T00:00:00Z")
            if lag > max_lag:
                out.append(f"CN pointer names {cn.get('index_version')} ({cn.get('generated_at')}), "
                           f"GitHub's {gh.get('index_version')} ({gh.get('generated_at')}): {lag} behind")
    if last_commit is not None:
        sha, at = last_commit
        if not contains(sha, gh.get("source_commit") or "") and now - at > grace:
            out.append(f"main's newest index commit {sha[:8]} ({at:%Y-%m-%dT%H:%MZ}) is not in GitHub's pointer "
                       f"(built from {str(gh.get('source_commit'))[:8]})")
    return out


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("--repo", default="xlings-res/xim-index")
    ap.add_argument("--max-lag-hours", type=float, default=6)
    ap.add_argument("--grace-minutes", type=float, default=30)
    ap.add_argument("--skip-gitcode", action="store_true")
    args = ap.parse_args(argv)
    github = fetch(GITHUB_RAW.format(repo=args.repo))
    gitcode = None if args.skip_gitcode else fetch(GITCODE_RAW.format(repo=args.repo), GITCODE_API.format(repo=args.repo))
    pathspec = [f":(glob){p}" for p in index_scope()]
    line = git("log", "-1", "--format=%H %ct", "origin/main", "--", *pathspec)
    last = None
    if line:
        sha, ts = line.split()
        last = (sha, dt.datetime.fromtimestamp(int(ts), dt.timezone.utc))

    def contains(sha: str, source: str) -> bool:
        if not source:
            return False
        return subprocess.run(["git", "-C", str(ROOT), "merge-base", "--is-ancestor", sha, source]).returncode == 0

    found = problems(github, gitcode, dt.datetime.now(dt.timezone.utc), dt.timedelta(hours=args.max_lag_hours),
                     last, contains, dt.timedelta(minutes=args.grace_minutes))
    gh = github["indexes"]["xim"]
    print(f"GitHub: {gh.get('index_version')} at {gh.get('generated_at')}")
    if gitcode is not None:
        cn = gitcode["indexes"].get("xim") or {}
        print(f"GitCode: {cn.get('index_version')} at {cn.get('generated_at')}")
    for p in found:
        print(f"::error title=index freshness::{p}")
    return 1 if found else 0


if __name__ == "__main__":
    sys.exit(main())
