#!/usr/bin/env python3
"""A raised client floor is served by the snapshot below it.

An xlings below the index's floor (`index-compat.json`, `requires.xlings.min`) reads
only older snapshots (xlings docs/specs/index-version-contract.md; upgrade and
compatibility §6). Its `xlings self update` reaches the floor only if the snapshot
before the raise already carries that xlings release; otherwise every client below
the floor is told to update to a version it cannot get, and keeps the packages of
the old snapshot. So a change that raises the floor is checked against its base:
the base's `pkgs/x/xlings.lua` names the new floor's version on every platform.
The order is: xlings' release, its index entry merged and published, then the floor.

    check-floor-servable.py <base-ref>
"""
from __future__ import annotations

import json
import re
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from lua_table import PLATFORMS, platform_body  # noqa: E402


def floor_of(text: str | None) -> str | None:
    if not text:
        return None
    try:
        return json.loads(text).get("requires", {}).get("xlings", {}).get("min")
    except (ValueError, AttributeError):
        return None


def version_key(version: str) -> tuple[int, ...]:
    return tuple(int(p) for p in re.findall(r"\d+", version))


def problems(head_compat: str | None, base_compat: str | None, base_xlings: str | None) -> list[str]:
    """What keeps a client below the raised floor from reaching it; empty when nothing."""
    head, base = floor_of(head_compat), floor_of(base_compat)
    if not head or (base and version_key(head) <= version_key(base)):
        return []
    missing = [p for p in PLATFORMS
               if f'["{head}"]' not in platform_body(base_xlings or "", p)]
    if not missing:
        return []
    return [f"the floor rises to xlings {head}, and the snapshot below it serves no xlings {head} "
            f"for {', '.join(missing)}: a client below the floor reads that snapshot and cannot "
            f"update to the floor. Merge xlings {head}'s index entry first (openxlings/xlings "
            "tools/bump_index.py), let main publish it, then raise the floor."]


def at(ref: str, path: str) -> str | None:
    shown = subprocess.run(["git", "show", f"{ref}:{path}"], capture_output=True, text=True)
    return shown.stdout if shown.returncode == 0 else None


def main(argv: list[str]) -> int:
    if len(argv) != 2:
        print(__doc__.strip().splitlines()[-1].strip(), file=sys.stderr)
        return 2
    base = argv[1]
    head_compat = Path("index-compat.json").read_text() if Path("index-compat.json").is_file() else None
    found = problems(head_compat, at(base, "index-compat.json"), at(base, "pkgs/x/xlings.lua"))
    for p in found:
        print(f"::error::{p}")
    if not found:
        print(f"ok: the floor ({floor_of(head_compat) or 'none'}) is served below it")
    return 1 if found else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
