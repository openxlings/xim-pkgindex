"""The freshness alarm: a CN pointer behind by more than the bound, or an index
commit on main the GitHub pointer does not contain after the grace period."""

from __future__ import annotations

import datetime as dt
import sys
from pathlib import Path

import pytest

pytestmark = pytest.mark.static

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "tools"))

import index_freshness as f  # noqa: E402

NOW = dt.datetime(2026, 12, 4, 12, 0, tzinfo=dt.timezone.utc)


def pointer(version, at, source="s" * 40):
    return {"indexes": {"xim": {"index_version": version, "generated_at": at, "source_commit": source}}}


def run(github, gitcode, last=None, contained=True):
    return f.problems(github, gitcode, NOW, dt.timedelta(hours=6), last, lambda sha, src: contained,
                      dt.timedelta(minutes=30))


def test_in_step_is_quiet():
    assert run(pointer("a", "2026-12-04T11:00:00Z"), pointer("a", "2026-12-04T11:00:00Z")) == []


def test_cn_within_the_bound_is_quiet_and_past_it_alarms():
    gh = pointer("b", "2026-12-04T11:00:00Z")
    assert run(gh, pointer("a", "2026-12-04T06:00:00Z")) == []
    found = run(gh, pointer("a", "2026-12-04T04:00:00Z"))
    assert len(found) == 1 and "CN pointer" in found[0]


def test_an_unpublished_index_commit_alarms_after_the_grace_only():
    gh = pointer("a", "2026-12-04T11:00:00Z")
    fresh = ("c" * 40, NOW - dt.timedelta(minutes=10))
    stale = ("c" * 40, NOW - dt.timedelta(hours=2))
    assert run(gh, None, fresh, contained=False) == []
    assert len(run(gh, None, stale, contained=False)) == 1
    assert run(gh, None, stale, contained=True) == []
