#!/usr/bin/env python3
"""Choose the GitCode organisation for a per-package mirror.

`xlings-res` is at GitCode's 500-project cap, so new packages go to one of the
four overflow orgs. The choice is deterministic, except for explicitly pinned
exceptions (the existing `gitany` project in `xlings-res-1`). A package that
already has a project in any candidate org keeps it: publishing must be
idempotent, not re-create the same package under a second name.

GitHub stays per-package under `xlings-res`; only the GitCode side moves.
"""

from __future__ import annotations

import hashlib
import json
from pathlib import Path
from typing import Callable

DEFAULT_ORG = "xlings-res"
CANDIDATES = ("xlings-res-1", "xlings-res-2", "xlings-res-3", "xlings-res-4")
GUARD = 480
PINNED = {"gitany": "xlings-res-1"}
PINNED_FILE = Path(".github/mirror-orgs.json")


class QuotaError(RuntimeError):
    """No GitCode org has room under the guard."""


def load_pinned(path: Path = PINNED_FILE) -> dict[str, str]:
    if not path.is_file():
        return dict(PINNED)
    data = json.loads(path.read_text(encoding="utf-8"))
    pinned = data.get("pinned", data)
    if not isinstance(pinned, dict) or not all(isinstance(k, str) and isinstance(v, str)
                                               for k, v in pinned.items()):
        raise ValueError(f"{path}: pinned must be a mapping of package -> org")
    return {**PINNED, **pinned}


def preferred_order(package: str) -> tuple[str, ...]:
    """The four overflow orgs in a stable, package-dependent order."""
    start = int(hashlib.sha256(package.encode()).hexdigest()[:8], 16) % len(CANDIDATES)
    return tuple(CANDIDATES[(start + i) % len(CANDIDATES)] for i in range(len(CANDIDATES)))


def resolve(package: str, *, exists: Callable[[str, str], bool],
            count: Callable[[str], int], pinned: dict[str, str] | None = None) -> str:
    pinned = PINNED if pinned is None else pinned
    if package in pinned:
        return pinned[package]
    # Reuse any org that already has the project. This includes the full
    # xlings-res org: existing packages keep their published URL.
    for org in (DEFAULT_ORG,) + CANDIDATES:
        if exists(org, package):
            return org
    for org in preferred_order(package):
        if count(org) < GUARD:
            return org
    raise QuotaError("all GitCode mirror orgs are at the 480-project guard")
