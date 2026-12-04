#!/usr/bin/env python3
"""Publish a built xim-index: the artifact to its releases, then the pointer.

    publish_index.py artifact --version V --dir D [--name N] [--skip-github] [--skip-gitcode] [--dry-run]
    publish_index.py pointers --dir D [--client-latest VERSION] [--skip-github] [--skip-gitcode] [--dry-run]

`artifact` uploads `<base>.tar.gz` (and its manifest, on GitHub's archive) as one
gitany plan: per platform, the archive release `v<version>` (and on GitHub the
rolling release `latest`) is ensured, then every file is uploaded ensured by its digest.
The same bytes under the same name are `unchanged`, so a scheduled run of an
unchanged HEAD writes nothing; other bytes under a published name fail (8).
Before the upload the rolling release on GitHub is trimmed to the newest
versions of this index whose archive holds the same file (a release holds at
most 1000 assets). The manifest is copied to `xim-index[-<name>]-latest.json`
in D for the pointer step.

The legacy release-asset pointer (`xim-index[-<name>]-latest.json` on `latest`)
is frozen: clients from 0.4.54 read the repository file, older ones fall back to
a clone; its last copy stays (.agents/docs/2026-12-04-gitany-ci-ecosystem-design.md, D1).

`pointers` merges the `*-latest.json` of D into the combined pointer
`xim-index-pointers.json` of the index repository, on each platform: read it,
merge this index's keys (tools/merge_index_pointer.py), and write it only while
it is still at the sha that was read. A writer that came first is a conflict;
the merge is redone on the new file, up to three times, and a pointer that
cannot be written fails the step.

Accounts: GITANY_TOKEN_GITHUB and GITANY_TOKEN_GITCODE in the step's environment.
"""

from __future__ import annotations

import argparse
import glob
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

import gitany_client as g  # noqa: E402
import xim_index_rolling as rolling  # noqa: E402

ROLLING_TAG = "latest"
POINTER = "xim-index-pointers.json"
HERE = Path(__file__).resolve().parent


def log(message: str) -> None:
    print(f"[publish] {message}", flush=True)


def platforms(args) -> list[tuple[str, str, str]]:
    """(plan platform, host, repository) of each leg this run writes."""
    out = []
    if not args.skip_github:
        out.append(("github", g.GITHUB, args.github_repo))
    if not args.skip_gitcode:
        out.append(("gitcode", g.GITCODE, args.gitcode_repo))
    return out


# --- the artifact ----------------------------------------------------------------------------

def base_name(version: str, name: str) -> str:
    return f"xim-index-{name}-{version}" if name else f"xim-index-{version}"


def latest_name(name: str) -> str:
    return f"xim-index-{name}-latest.json" if name else "xim-index-latest.json"


def artifact_plan(args, art: Path, man: Path) -> list[dict]:
    archive = f"v{args.version}"
    entries: list[dict] = []
    for platform, _host, repo in platforms(args):
        # GitHub's archive keeps the manifest beside the artifact; the rolling
        # release and GitCode carry the artifact alone, as before.
        archive_files = {art.name: {"file": str(art), "sha256": g.sha256_file(art)}}
        if platform == "github":
            archive_files[man.name] = {"file": str(man), "sha256": g.sha256_file(man)}
        entries += g.plan_entries(platform, repo, [archive], archive_files, g.plan_steps(entries))
        # GitCode's rolling release lists 1427 assets and serves almost none of them
        # (11 of 12 sampled answer 404 "path does not exist", 2026-12-04), while its
        # archive releases serve: a client reads v<version> first, so GitCode gets
        # the archive alone and its rolling release is left as it is.
        if platform == "github":
            rolling_files = {art.name: archive_files[art.name]}
            entries += g.plan_entries(platform, repo, [ROLLING_TAG], rolling_files, g.plan_steps(entries))
    return entries


def cmd_artifact(args) -> int:
    d = Path(args.dir)
    base = base_name(args.version, args.name)
    art, man = d / f"{base}.tar.gz", d / f"{base}.manifest.json"
    for f in (art, man):
        if not f.is_file():
            log(f"missing {f}")
            return 1
    # the pointer step reads this copy of the manifest
    shutil.copyfile(man, d / latest_name(args.name))
    plan = artifact_plan(args, art, man)
    if not plan:
        log("no platform selected")
        return 0
    if not args.skip_github:
        rolling.trim(args.github_repo, ROLLING_TAG, args.name, args.keep, dry_run=args.dry_run)
    with tempfile.NamedTemporaryFile("w", suffix=".plan.json", delete=False, encoding="utf-8") as stream:
        json.dump(plan, stream, indent=2)
        plan_path = Path(stream.name)
    try:
        steps = g.mirror(plan_path, execute=not args.dry_run, parallel=4)
    finally:
        plan_path.unlink(missing_ok=True)
    for step in steps:
        target = step.get("target") or {}
        log(f"{step.get('platform')} {target.get('tag', '')} {step.get('file') or 'release'}: "
            f"{step.get('result') or step.get('status')}")
    legs = ", ".join(f"{p}:{repo}" for p, _h, repo in platforms(args))
    log(f"published {base} to {legs} (tags v{args.version}, {ROLLING_TAG}); pointer {latest_name(args.name)} in {d}")
    return 0


# --- the pointer -----------------------------------------------------------------------------

def combined(d: Path) -> dict:
    """The pointers of D as one document: `xim-index-latest.json` is key "xim",
    `xim-index-<name>-latest.json` key "<name>"."""
    indexes = {}
    for f in sorted(glob.glob(str(d / "*-latest.json"))):
        m = re.match(r"xim-index-(?:(.+)-)?latest\.json$", os.path.basename(f))
        if not m:
            continue
        indexes[m.group(1) or "xim"] = json.loads(Path(f).read_text(encoding="utf-8"))
    return {"format_version": 2, "indexes": indexes}


def merged(existing: str | None, incoming: Path, client_latest: str) -> str:
    """The published pointer with this run's keys merged in (merge_index_pointer.py)."""
    with tempfile.TemporaryDirectory() as tmp:
        dst = Path(tmp) / POINTER
        if existing is not None:
            dst.write_text(existing, encoding="utf-8")
        cmd = [sys.executable, str(HERE / "merge_index_pointer.py"), str(dst), str(incoming)]
        if client_latest:
            cmd.append(f"--client-latest=xlings={client_latest}")
        subprocess.run(cmd, check=True, timeout=60)
        return dst.read_text(encoding="utf-8")


def write_pointer(host: str, repo: str, incoming: Path, client_latest: str, dry_run: bool) -> str:
    """One platform's pointer, compare-and-swap; 'unchanged', 'created' or 'updated'."""
    for attempt in range(1, 4):
        current = g.file_get(host, repo, POINTER)
        text = merged(None if current is None else current.get("text") or "", incoming, client_latest)
        if current is not None and current.get("sha") == g.git_blob_id(text.encode("utf-8")):
            return "unchanged"
        if dry_run:
            return "would write"
        with tempfile.NamedTemporaryFile("w", suffix=".json", delete=False, encoding="utf-8") as stream:
            stream.write(text)
            source = Path(stream.name)
        try:
            done = g.file_put(host, repo, POINTER, source, "chore: update combined index pointer",
                              expect_sha="" if current is None else str(current.get("sha") or ""))
            return str(done.get("action") or "updated")
        except g.GitanyError as exc:
            if exc.kind != "conflict" or attempt == 3:
                raise
            log(f"{host}: the pointer moved while it was merged; reading it again ({attempt})")
        finally:
            source.unlink(missing_ok=True)
    raise g.GitanyError("the pointer could not be written", kind="conflict", returncode=8)


def cmd_pointers(args) -> int:
    d = Path(args.dir)
    doc = combined(d)
    if not doc["indexes"]:
        log(f"no *-latest.json in {d}")
        return 1
    incoming = d / POINTER
    incoming.write_text(json.dumps(doc, indent=2), encoding="utf-8")
    log(f"combined {len(doc['indexes'])} index(es): {', '.join(sorted(doc['indexes']))}")
    failed = 0
    for _platform, host, repo in platforms(args):
        try:
            log(f"{host}/{repo}: {write_pointer(host, repo, incoming, args.client_latest, args.dry_run)}")
        except g.GitanyError as exc:
            failed += 1
            log(f"{host}/{repo}: pointer not written: {json.dumps(exc.record())}")
    return 1 if failed else 0


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    sub = parser.add_subparsers(dest="command", required=True)
    for name in ("artifact", "pointers"):
        p = sub.add_parser(name)
        p.add_argument("--dir", required=True)
        p.add_argument("--github-repo", default="xlings-res/xim-index")
        p.add_argument("--gitcode-repo", default="xlings-res/xim-index")
        p.add_argument("--skip-github", action="store_true")
        p.add_argument("--skip-gitcode", action="store_true")
        p.add_argument("--dry-run", action="store_true")
        if name == "artifact":
            p.add_argument("--version", required=True)
            p.add_argument("--name", default="")
            p.add_argument("--keep", type=int, default=int(os.environ.get("XIM_INDEX_ROLLING_KEEP", "50")))
        else:
            p.add_argument("--client-latest", default=os.environ.get("XLINGS_CLIENT_LATEST", ""))
    args = parser.parse_args(argv)
    try:
        return cmd_artifact(args) if args.command == "artifact" else cmd_pointers(args)
    except g.GitanyError as exc:
        log(f"failed: {exc} {json.dumps(exc.record())}")
        return exc.returncode or 1


if __name__ == "__main__":
    sys.exit(main())
