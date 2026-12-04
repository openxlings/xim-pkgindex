"""The overflow org choice is deterministic and never moves a published project."""

from __future__ import annotations

import sys
from pathlib import Path

import pytest

pytestmark = pytest.mark.static

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))

import mirror_orgs  # noqa: E402


def test_existing_project_in_xlings_res_is_grandfathered():
    seen = []

    def exists(org, package):
        seen.append((org, package))
        return org == "xlings-res"

    assert mirror_orgs.resolve("trdsql", exists=exists, count=lambda org: 500) == "xlings-res"
    assert seen[0] == ("xlings-res", "trdsql")


def test_existing_overflow_project_is_reused_not_duplicated():
    def exists(org, package):
        return org == "xlings-res-3"

    assert mirror_orgs.resolve("ffuf", exists=exists, count=lambda org: 0) == "xlings-res-3"


def test_new_package_uses_a_candidate_under_the_guard():
    def exists(org, package):
        return False

    counts = {"xlings-res-1": 480, "xlings-res-2": 0, "xlings-res-3": 0, "xlings-res-4": 0}
    org = mirror_orgs.resolve("newpkg", exists=exists, count=counts.get)
    assert org in mirror_orgs.CANDIDATES
    assert counts[org] < mirror_orgs.GUARD


def test_all_candidates_at_guard_raises_quota():
    with pytest.raises(mirror_orgs.QuotaError):
        mirror_orgs.resolve("newpkg", exists=lambda org, package: False,
                            count=lambda org: mirror_orgs.GUARD)


def test_pinned_exception_wins_and_is_loaded_from_the_repo_file():
    pinned = mirror_orgs.load_pinned(ROOT / ".github/mirror-orgs.json")
    assert pinned["gitany"] == "xlings-res-1"
    assert mirror_orgs.resolve("gitany", exists=lambda org, package: False,
                               count=lambda org: 500, pinned=pinned) == "xlings-res-1"
