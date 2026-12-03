#!/usr/bin/env python3
"""Select the index-registration tests a pull request must run.

The PR is the authoritative validation gate. One package's test must not red
every unrelated PR, but a changed package's reverse dependents and a small
canary set still run. Framework changes fall back to the full suite.
"""

from __future__ import annotations

import argparse
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DEFAULT_CANARIES = ("ncurses", "glibc", "trdsql")


def tests_for(package: str) -> list[Path]:
    return sorted((ROOT / "tests").glob(f"*/test_{package}.py"))


def select(packages: list[str], *, full: bool = False,
           canaries: tuple[str, ...] = DEFAULT_CANARIES) -> list[Path]:
    if full:
        return [ROOT / "tests"]
    selected: list[Path] = []
    for name in list(packages) + list(canaries):
        for path in tests_for(name):
            if path not in selected:
                selected.append(path)
    # Index-wide tests are not package-scoped; keep them in every scoped run.
    for pattern in ("test_index*.py", "test_ci*.py"):
        for path in sorted((ROOT / "tests").glob(pattern)):
            if path not in selected:
                selected.append(path)
    return selected


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--packages", default="")
    parser.add_argument("--full", action="store_true")
    parser.add_argument("--canaries", default=",".join(DEFAULT_CANARIES))
    args = parser.parse_args()
    packages = [Path(p).stem for p in args.packages.replace(",", " ").split() if p]
    canaries = tuple(c for c in args.canaries.split(",") if c)
    paths = select(packages, full=args.full, canaries=canaries)
    for path in paths:
        print(path.relative_to(ROOT))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
