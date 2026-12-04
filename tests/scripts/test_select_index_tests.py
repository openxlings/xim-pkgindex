"""Scoped L1 keeps the changed package and the canaries, and falls back to full."""

from pathlib import Path
import sys

import pytest

pytestmark = pytest.mark.static

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
import select_index_tests  # noqa: E402


def test_changed_package_and_canaries_are_selected():
    paths = select_index_tests.select(["trdsql"], canaries=("ncurses", "glibc"))
    names = {p.name for p in paths}
    assert "test_trdsql.py" in names
    assert "test_ncurses.py" in names
    assert "test_glibc.py" in names


def test_full_selects_the_whole_tree():
    assert select_index_tests.select([], full=True) == [ROOT / "tests"]
