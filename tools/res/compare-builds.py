#!/usr/bin/env python3
"""Compare two builds of one resource and say whether they agree.

    compare-builds.py <first> <second> <out>

tools/res/build.sh --twice builds a resource twice and calls this with the two
output directories. Every archive of the first must have a twin of the same
name and digest in the second. On a difference, the first file inside the two
archives that differs is named, with how it differs: the digest says that two
builds disagree; this says where.

The first build is copied to <out>, with rebuild.json beside it: what was
compared, and what came out. The result never goes inside the payload: the
first build cannot contain what the second gave.

Exit 0 when the two agree, 1 otherwise.
"""
from __future__ import annotations

import hashlib
import json
import shutil
import sys
import tarfile
from pathlib import Path


def sha256(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def member_digest(archive: tarfile.TarFile, member: tarfile.TarInfo) -> str:
    h = hashlib.sha256()
    with archive.extractfile(member) as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def first_difference(a: Path, b: Path) -> str | None:
    """What differs between two archives, member by member, in archive order."""
    with tarfile.open(a) as ta, tarfile.open(b) as tb:
        ma, mb = ta.getmembers(), tb.getmembers()
        for i in range(max(len(ma), len(mb))):
            if i >= len(ma):
                return f"only in the second build: {mb[i].name}"
            if i >= len(mb):
                return f"only in the first build: {ma[i].name}"
            x, y = ma[i], mb[i]
            if x.name != y.name:
                return f"member {i}: {x.name} in the first, {y.name} in the second"
            for attr in ("size", "mode", "type", "linkname", "uid", "gid", "mtime"):
                if getattr(x, attr) != getattr(y, attr):
                    return f"{x.name}: {attr} is {getattr(x, attr)} in the first, {getattr(y, attr)} in the second"
            if x.isfile() and member_digest(ta, x) != member_digest(tb, y):
                return f"{x.name}: the bytes differ ({x.size} bytes)"
    return None


def main() -> int:
    first, second, out = (Path(p) for p in sys.argv[1:4])
    assets = sorted(p for p in first.iterdir() if p.is_file() and not p.name.endswith(".sha256"))
    if not assets:
        print(f"::error::compare-builds: nothing was built into {first}")
        return 1
    rows, agree = [], True
    for asset in assets:
        twin = second / asset.name
        if not twin.is_file():
            print(f"::error::compare-builds: the second build did not make {asset.name}")
            agree = False
            continue
        d1, d2 = sha256(asset), sha256(twin)
        row = {"name": asset.name, "sha256": d1, "second_build": d2, "same": d1 == d2}
        if d1 != d2:
            agree = False
            row["difference"] = first_difference(asset, twin) if asset.name.endswith((".gz", ".xz", ".bz2")) \
                else "the files differ"
            print(f"::error::compare-builds: {asset.name} differs between the two builds: {row['difference']}")
        rows.append(row)
    shutil.copytree(first, out, dirs_exist_ok=True)
    (out / "rebuild.json").write_text(
        json.dumps({"same_host": agree, "assets": rows}, indent=2) + "\n", encoding="utf-8")
    if agree:
        print("[res] reproducible on this machine: " + ", ".join(f"{r['name']} {r['sha256'][:12]}" for r in rows))
        return 0
    return 1


if __name__ == "__main__":
    sys.exit(main())
