#!/usr/bin/env python3
"""Publish res-build artifacts to xlings-res releases, region by region.

    tools/res/publish.py <artifacts-dir>                         # dry run: what it would do
    tools/res/publish.py <artifacts-dir> --execute [--region global|cn|all]
    tools/res/publish.py <artifacts-dir> --admission <topic>     # the batch record, from read-backs

<artifacts-dir> holds the artifacts of the build runs, unpacked: one directory per artifact,
named res-<what>-<version>-<arch>, each with its payloads (one, or one per host a build makes
on that architecture: llvm's Linux and Windows archives) and a .sha256 beside each.

Two regions, and one build is the authority (docs/11-official-resources.md, gate 2):

    global   github.com/xlings-res/<package>
    cn       gitcode.com/<org>/<package>, where tools/mirror_orgs.py chooses <org>

The digest is computed here from the artifact, and the plan that uploads it carries that digest.
What a region already holds is compared by digest and never replaced (gate 5): an asset of the
same name with other bytes is `kept-published` and said so.

GitHub is written by the res-build publish job (a build on main). GitCode is filled from a CN
machine with `--region cn`, because GitHub's runners stall on GitCode's object storage. An
artifact directory that holds no payload there is filled from its GitHub release, the authority,
and checked against its sidecar like any other. GitCode's 401 after several uploads in a row
(gitany#28) is why a region is re-runnable: a step that already holds the right bytes changes
nothing.

`--admission` reads every asset back from both regions and writes the batch record under
.agents/docs/, schema 1 (the shape of 2026-10-08-llvm-2313-aarch64-resource-admission.json).
A recipe names a digest copied from that record, never one typed by hand.
"""
from __future__ import annotations

import argparse
import datetime as dt
import hashlib
import json
import os
import re
import sys
import tarfile
import tempfile
from pathlib import Path
from typing import Any

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import xpkg_ci  # noqa: E402  (mirror orgs, repository provisioning)
gitany = xpkg_ci.gitany_client  # noqa: E402

REPO_ROOT = Path(__file__).resolve().parents[2]
# What tools/res/build.sh calls a resource, where its releases live.
PACKAGE = {"kernel-virt": "linux-kernel-virt"}
# A region: the host its API answers on, and gitany's name for the platform.
REGIONS = {"global": gitany.GITHUB, "cn": gitany.GITCODE}
PLATFORM = {"global": "github", "cn": "gitcode"}


def sha256(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def api_digest(asset: dict[str, Any]) -> str:
    return str(asset.get("digest") or "").removeprefix("sha256:")




def downloaded_digest(repo: str, tag: str, name: str) -> tuple[str, int | None]:
    """A CN asset's digest, read by downloading it.

    GitCode's release API lists no assets (measured 2026-12-09: the object carries body,
    timestamps, tag and url, and no assets), so a region that cannot answer with a digest
    is asked for the bytes. A download that fails is an attempt, not a verdict: the caller
    records MISSING OR DIFFERENT.
    """
    with tempfile.TemporaryDirectory() as tmp:
        out = Path(tmp) / name
        try:
            gitany.asset_download(gitany.GITCODE, repo, tag, name, out)
            data = out.read_bytes()
        except gitany.GitanyError:
            return "", None
        return hashlib.sha256(data).hexdigest(), len(data)
def github_repo(package: str) -> str:
    return f"{xpkg_ci.GITHUB_ORG}/{package}"


def region_repo(region: str, package: str) -> str:
    """`owner/repo` on the region's host: xlings-res on GitHub; on GitCode what mirror_orgs resolved."""
    if region == "global":
        return github_repo(package)
    return xpkg_ci.resolve_gitcode_repo(package)


def take_from_github(art: Path, package: str, version: str, arch: str) -> list[Path]:
    """The payloads of a release for this architecture, downloaded with their sidecars.

    An artifact directory with no payload in it names a release and an architecture; the
    GitHub release says which files that is. Each is checked against its sidecar by the caller,
    as a file of a build is."""
    listed = gitany.asset_list(gitany.GITHUB, github_repo(package), version)
    names = [a["name"] for a in listed or []
             if not a["name"].endswith(".sha256") and f"-{version}-linux-{arch}" in a["name"]]
    if not names:
        raise SystemExit(f"::error::{art.name}: no payload here, and none for linux-{arch} on "
                         f"github.com/{github_repo(package)}@{version}")
    for name in names:
        # Downloaded every time, a file already there included: one its sidecar refused is not
        # trusted twice.
        for want in (name, name + ".sha256"):
            gitany.asset_download(gitany.GITHUB, github_repo(package), version, want, art / want)
    return [art / name for name in names]


def verified(payloads: list[Path]) -> list[tuple[Path, Path, str]]:
    """`(<payload>, <sidecar>, <digest>)` for each file whose sidecar agrees with its bytes."""
    good = []
    for payload in payloads:
        sidecar = payload.with_name(payload.name + ".sha256")
        digest = sha256(payload) if payload.is_file() else ""
        if digest and sidecar.is_file() and sidecar.read_text().split()[0] == digest:
            good.append((payload, sidecar, digest))
    return good


def collect(root: Path, fill: bool = False) -> list[dict[str, Any]]:
    """One row per payload under <root>/res-*, its digest checked against its sidecar.

    `fill`: a directory with no payload in it is filled from its GitHub release (the cn run, on
    a machine that did not build). A payload that is there and fails its sidecar is refused: it
    is named, and whoever runs this deletes it and runs again."""
    rows: list[dict[str, Any]] = []
    for art in sorted(p for p in root.iterdir() if p.is_dir() and p.name.startswith("res-")):
        # A payload is every file that is neither a sidecar nor what the build wrote about itself.
        payloads = sorted(f for f in art.iterdir() if f.is_file() and not f.name.endswith(".sha256")
                          and f.name != "rebuild.json" and not f.name.startswith("README"))
        what_version, arch = art.name[len("res-"):].rsplit("-", 1)
        # <what>-<version>: the version starts at the first dash before a digit.
        i = next(i for i, c in enumerate(what_version) if c == "-" and what_version[i + 1:i + 2].isdigit())
        what, version = what_version[:i], what_version[i + 1:]
        package = PACKAGE.get(what, what.removesuffix("-openkal"))   # an image is its package's, on openkal
        good = verified(payloads)
        if fill and not payloads:
            payloads = take_from_github(art, package, version, arch)
            good = verified(payloads)
        if not good:
            if payloads:
                raise SystemExit(f"::error::{payloads[0].name}: its .sha256 does not match its bytes")
            raise SystemExit(f"::error::{art.name}: no payload")
        for payload, sidecar, digest in good:
            rows.append({"package": package, "what": what, "tag": version, "arch": arch,
                         "artifact": art, "file": payload, "sidecar": sidecar, "sha256": digest})
    # One file built on two machines (an image, for both architectures) is the same bytes, or there is no telling which.
    first: dict[tuple[str, str, str], dict[str, Any]] = {}
    for row in rows:
        other = first.setdefault((row["package"], row["tag"], row["file"].name), row)
        if other["sha256"] != row["sha256"]:
            raise SystemExit(f"::error::{row['file'].name}: {other['artifact'].name} and {row['artifact'].name} differ")
    return rows


def provenance_of(payload: Path) -> tuple[str, str]:
    """The payload's README.provenance: its first line, and the commit its builder block names."""
    try:
        with tarfile.open(payload) as tar:
            member = next(m for m in tar.getmembers() if m.name.endswith("README.provenance"))
            text = tar.extractfile(member).read().decode("utf-8", "replace")  # type: ignore[union-attr]
    except (tarfile.ReadError, StopIteration, OSError):
        return "", ""
    first = text.splitlines()[0] if text else ""
    found = re.search(r"^ {2}commit: (\S+)$", text, re.M)
    return first, found.group(1) if found else ""


def release_notes(row: dict[str, Any], first: str, commit: str) -> str:
    where = f" at commit {commit}" if commit and commit != "unknown" else ""
    return (f"{row['package']} {row['tag']}: {first}\n\n"
            f"Built by xim-pkgindex tools/res/build.sh{where}. The source tarball and its digest are "
            f"tools/res/inputs.txt at that commit; README.provenance inside the payload names every "
            f"input, the container and its checks. A published asset never changes: other bytes are "
            f"another version or revision.")


def upload_plan(row: dict[str, Any], region: str, repo: str) -> list[dict[str, Any]]:
    return gitany.plan_for([(PLATFORM[region], repo, row["tag"], {
        row["file"].name: {"file": str(row["file"]), "sha256": row["sha256"]},
        row["sidecar"].name: {"file": str(row["sidecar"]), "sha256": sha256(row["sidecar"])},
    })])


def publish(root: Path, execute: bool, regions: list[str]) -> int:
    rows = collect(root, fill="cn" in regions)
    results: list[dict[str, Any]] = []
    provisioned: set[str] = set()
    for row in rows:
        package = row["package"]
        try:
            for region in regions:
                repo = region_repo(region, package)
                host = REGIONS[region]
                listed = gitany.asset_list(host, repo, row["tag"])
                existing = {a["name"]: api_digest(a) for a in listed or []}
                base = {"package": row["package"], "what": row["what"], "tag": row["tag"], "arch": row["arch"],
                        "sha256": row["sha256"], "file": row["file"].name, "artifact": row["artifact"].name,
                        "region": region, "repo": repo}
                if row["file"].name in existing:
                    same = existing[row["file"].name] == row["sha256"]
                    results.append({**base, "action": "published" if same else "kept-published",
                                    "published_sha256": existing[row["file"].name]})
                    continue
                results.append({**base, "action": "create-release" if listed is None else "upload"})
                if not execute:
                    continue
                # Both repositories of a package are ensured together, once.
                if package not in provisioned:
                    problem = xpkg_ci.ensure_mirror_repos(
                        package, github_repo(package), region_repo("cn", package))
                    if problem:
                        raise SystemExit(f"::error::{problem}")
                    provisioned.add(package)
                first, commit = provenance_of(row["file"])
                if commit.endswith("+dirty"):
                    raise SystemExit(f"::error::{row['file'].name} was built from a tree with uncommitted "
                                     f"changes: publish a build of a commit, which another machine can rebuild")
                if listed is None:
                    gitany.release_create(host, repo, row["tag"], row["tag"],
                                          release_notes(row, first, commit))
                plan_path = root / f"publish-plan-{region}.json"
                plan_path.write_text(json.dumps(upload_plan(row, region, repo), indent=2), encoding="utf-8")
                gitany.mirror(plan_path, execute=True)
        except gitany.GitanyError as exc:
            print(f"::error::xlings-res/{package}@{row['tag']} {row['file'].name}: {exc}")
            return 1
    for r in results:
        print(f"{r['action']:<15} {r['region']:<6} {r['repo']:<28} {r['tag']:<16} {r['file']}  {r['sha256']}")
    (root / "published.json").write_text(json.dumps(results, indent=2), encoding="utf-8")
    return 0


def admission(root: Path, topic: str) -> int:
    """The batch record: every asset read back from both regions and compared with the artifact."""
    rows = collect(root)
    record: dict[str, Any] = {
        "schema": 1, "status": "passed", "commit": "", "run_id": os.environ.get("GITHUB_RUN_ID", ""),
        "source_commit": "", "source_run_id": os.environ.get("GITHUB_RUN_ID", ""),
        "scope": f"{topic}: the res-build artifacts of this batch, both regions read back by API digest",
        "archives": {}, "gates": {"rebuild": {}},
        "index_activation": "the recipes of this batch name these digests",
        "global_api_resources": [], "mirror_verification": [],
        "delivery": {"global": "API digest against the artifact", "cn": "API digest, or the asset's bytes where the API lists none, against the artifact"},
    }
    ok = True
    for row in rows:
        package, name = row["package"], row["file"].name
        record["archives"][name] = row["sha256"]
        record["commit"] = record["commit"] or provenance_of(row["file"])[1]
        rebuild = row["artifact"] / "rebuild.json"
        if rebuild.is_file():
            record["gates"]["rebuild"][name] = {"same_host": json.loads(rebuild.read_text(encoding="utf-8"))["same_host"]}
        try:
            repos = {region: region_repo(region, package) for region in REGIONS}
        except gitany.GitanyError as exc:
            print(f"::error::{package}: {exc}")
            return 1
        mirror: dict[str, Any] = {"name": name, "tag": row["tag"], "sha256": row["sha256"],
                                  "size": None, "repo": repos["global"], "cn_repo": repos["cn"]}
        for region, repo in repos.items():
            asset = next((a for a in gitany.asset_list(REGIONS[region], repo, row["tag"]) or []
                          if a["name"] == name), None)
            digest = api_digest(asset) if asset else ""
            size = (asset or {}).get("size")
            how = "verified API digest"
            if not digest and region == "cn":
                digest, size = downloaded_digest(repo, row["tag"], name)
                how = "verified download digest"
            good = digest == row["sha256"]
            ok = ok and good
            mirror[region] = how if good else "MISSING OR DIFFERENT"
            mirror["size"] = mirror["size"] or size
            if region == "global":
                record["global_api_resources"].append({
                    "archive": name, "sha256": row["sha256"], "size": (asset or {}).get("size"),
                    "url": f"https://github.com/{repo}/releases/download/{row['tag']}/{name}",
                    "api_digest": digest, "asset_id": (asset or {}).get("id")})
        record["mirror_verification"].append(mirror)
    if not ok:
        record["status"] = "incomplete"
    path = REPO_ROOT / ".agents" / "docs" / f"{dt.date.today().isoformat()}-{topic}-resource-admission.json"
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(record, indent=2) + "\n", encoding="utf-8")
    print(f"{'admitted' if ok else 'INCOMPLETE'}: {len(rows)} asset(s), both regions -> {path.name}")
    return 0 if ok else 1


def main() -> int:
    ap = argparse.ArgumentParser(description="Publish res-build artifacts to xlings-res releases.")
    ap.add_argument("artifacts", type=Path)
    ap.add_argument("--execute", action="store_true", help="upload; the default only says what it would do")
    ap.add_argument("--region", choices=["global", "cn", "all"], default="global")
    ap.add_argument("--admission", metavar="TOPIC", help="write the batch record for this topic instead")
    args = ap.parse_args()
    if args.admission:
        return admission(args.artifacts, args.admission)
    regions = ["global", "cn"] if args.region == "all" else [args.region]
    return publish(args.artifacts, args.execute, regions)


if __name__ == "__main__":
    sys.exit(main())
