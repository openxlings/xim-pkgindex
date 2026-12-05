"""Credentials must not survive a trip through a log, an issue or an artifact."""

from __future__ import annotations

import sys
from pathlib import Path

import pytest

pytestmark = pytest.mark.static

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))

import redact  # noqa: E402
import xpkg_mirror_queue  # noqa: E402


VECTORS = (
    "https://api.gitcode.com/api/v5/repos/xlings-res/ffuf/releases/2.3.0/obs_callback?access_token=abc123",
    "https://oauth2:abc123@gitcode.com/xlings-res/xim-index.git",
    "https://Sunrisepeak:abc123@gitcode.com/xlings-res/xim-index.git",
    "PRIVATE-TOKEN: abc123",
    '{"url":".../obs_callback?access_token=abc123","code":"CallBack"}',
    "Authorization: Bearer abc123",
    "ghp_aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa",
    "github_pat_aaaaaaaaaaaaaaaaaaaaaaaaaaaaaa",
    "glpat-aaaaaaaaaaaaaaaaaaaa",
    "x-access-token:abc123",
)


@pytest.mark.parametrize("text", VECTORS)
def test_known_credential_forms_are_redacted(text):
    result = redact.redact(text)
    assert "abc123" not in result
    assert "ghp_" not in result
    assert "github_pat_" not in result
    assert "glpat-" not in result
    assert len(result) <= 300


def test_literal_secret_value_wins_over_patterns(monkeypatch):
    monkeypatch.setenv("GITCODE_TOKEN", "unpredictable-value-123456")
    result = redact.redact("failed with unpredictable-value-123456 in the body")
    assert "unpredictable-value-123456" not in result
    assert "<redacted>" in result


def test_safe_url_drops_userinfo_query_and_fragment():
    result = redact.safe_url(
        "https://user:secret@gitcode.com/xlings-res/xim-index.git?access_token=abc123#frag"
    )
    assert result == "https://gitcode.com/xlings-res/xim-index.git"


def test_scrub_redacts_every_line_not_only_the_last(monkeypatch):
    monkeypatch.delenv("GITCODE_TOKEN", raising=False)
    text = (
        "first line https://oauth2:abc123@gitcode.com/xlings-res/xim-index.git\n"
        "second line ?access_token=abc123\n"
        "tail"
    )
    result = xpkg_mirror_queue.scrub(text)
    assert "abc123" not in result
    assert "\n" not in result


def test_issue_body_state_block_and_table_are_redacted():
    pending = {
        "ffuf": {
            "step": "mirror",
            "error": "https://oauth2:abc123@gitcode.com/xlings-res/ffuf.git?access_token=abc123",
        }
    }
    body = xpkg_mirror_queue.render_body(pending)
    assert "abc123" not in body
    assert "access_token" not in body
    assert "oauth2:abc123" not in body
