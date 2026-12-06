"""GitCode index writes stay behind INDEX_GITCODE_ENABLED, and the pointer is a
compare-and-swap through gitany: no token in a URL, no git push."""

from pathlib import Path

import pytest

pytestmark = pytest.mark.static

ROOT = Path(__file__).resolve().parents[2]
WORKFLOWS = ROOT / ".github" / "workflows"


def test_the_pointer_is_written_through_gitany_not_git_over_https():
    text = (ROOT / "tools/publish_index.py").read_text(encoding="utf-8")
    assert "file_put" in text and "expect_sha" in text
    assert "git push" not in text and "GIT_ASKPASS" not in text
    assert not (ROOT / "tools/push_index_pointers.sh").exists()


def test_gitcode_index_is_behind_the_release_train_flag():
    text = (WORKFLOWS / "release-train.yml").read_text(encoding="utf-8")
    assert "INDEX_GITCODE_ENABLED" in text
    assert "--skip-gitcode" in text


def test_automatic_mirror_workflow_is_gone():
    assert not (WORKFLOWS / "xpkg-mirror.yml").exists()
