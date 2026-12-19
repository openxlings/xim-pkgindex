#!/usr/bin/env python3
"""A raised client floor is served by the snapshot below it (.github/scripts/check-floor-servable.py).

A client below the floor reads the snapshot before the raise; its `self update` reaches the floor
only if that snapshot carries the floor's xlings on every platform.
"""
from pathlib import Path
import importlib.util
import json
import sys

ROOT = Path(__file__).resolve().parents[2]
spec = importlib.util.spec_from_file_location("floor", ROOT / ".github/scripts/check-floor-servable.py")
floor = importlib.util.module_from_spec(spec)
spec.loader.exec_module(floor)


def compat(version):
    return json.dumps({"requires": {"xlings": {"min": version}}})


def recipe(versions_by_platform):
    blocks = []
    for platform, versions in versions_by_platform.items():
        entries = "\n".join(f'            ["{v}"] = {{ ref = "x" }},' for v in versions)
        blocks.append(f"        {platform} = {{\n{entries}\n        }},")
    return "package = {\n    xpm = {\n" + "\n".join(blocks) + "\n    },\n}\n"


OLD = {"linux": ["2026.12.18.1"], "macosx": ["2026.12.18.1"], "windows": ["2026.12.18.1"]}
NEW = {p: v + ["2026.12.19.1"] for p, v in OLD.items()}


def main():
    failures = []

    def expect(cond, what):
        if not cond:
            failures.append(what)

    expect(floor.problems(compat("2026.12.19.1"), compat("2026.12.5.1"), recipe(OLD)),
           "a floor raised above every xlings the base serves passed")
    expect(not floor.problems(compat("2026.12.19.1"), compat("2026.12.5.1"), recipe(NEW)),
           "a floor the base serves on every platform was refused")
    partial = dict(NEW, windows=["2026.12.18.1"])
    found = floor.problems(compat("2026.12.19.1"), compat("2026.12.5.1"), recipe(partial))
    expect(found and "windows" in found[0] and "linux" not in found[0],
           f"a platform without the floor's xlings was not named alone: {found}")
    expect(not floor.problems(compat("2026.12.5.1"), compat("2026.12.5.1"), recipe(OLD)),
           "an unchanged floor was checked")
    expect(not floor.problems(compat("2026.12.5.1"), compat("2026.12.19.1"), recipe(OLD)),
           "a lowered floor was checked")
    expect(not floor.problems(None, compat("2026.12.5.1"), recipe(OLD)), "a removed floor was checked")
    expect(floor.problems(compat("2026.12.19.1"), None, recipe(OLD)),
           "a first floor above every xlings the base serves passed")

    for f in failures:
        print(f"FAIL: {f}")
    if failures:
        sys.exit(1)
    print("ok: a raised floor is checked against the snapshot below it")


if __name__ == "__main__":
    main()
