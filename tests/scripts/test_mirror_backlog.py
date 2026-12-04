"""The #1293 backlog parser produces the exact mirror workflow input."""

from __future__ import annotations

import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))

import mirror_backlog  # noqa: E402


BODY = """<!-- xlings-res-mirror-state
{"pending": {"ffuf": {"step": "mirror", "error": "403"}, "ghq": {"step": "mirror", "error": "404"}}}
-->
# tracking
"""


def test_pending_names_are_sorted_and_joined(tmp_path):
    pending = mirror_backlog.read_pending(BODY)
    result = mirror_backlog.report(pending, tmp_path, validate=False)
    assert result["pending"] == 2
    assert result["packages"] == ["ffuf", "ghq"]
    assert result["command"] == "ffuf ghq"


def test_missing_state_block_is_empty():
    assert mirror_backlog.read_pending("# no state yet") == {}
