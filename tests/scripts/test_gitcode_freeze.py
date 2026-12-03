"""The hotfix keeps GitCode writes frozen while the token is rotated.

The assertions are intentionally about the current freeze, not a permanent
policy: the migration PR replaces them with the gitany path and its own tests.
"""

from pathlib import Path

import pytest

pytestmark = pytest.mark.static

ROOT = Path(__file__).resolve().parents[2]
WORKFLOWS = ROOT / ".github" / "workflows"


def test_pointer_script_has_no_token_in_url():
    text = (ROOT / "tools/push_index_pointers.sh").read_text(encoding="utf-8")
    assert "x-access-token:${" not in text
    assert "oauth2:${" not in text
    assert "GIT_ASKPASS" in text


def test_gitcode_index_is_behind_the_release_train_flag():
    text = (WORKFLOWS / "release-train.yml").read_text(encoding="utf-8")
    assert "INDEX_GITCODE_ENABLED" in text
    assert "--skip-gitcode" in text


def test_automatic_mirror_workflow_is_gone():
    assert not (WORKFLOWS / "xpkg-mirror.yml").exists()
