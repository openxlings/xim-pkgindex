"""The index publisher: one ensured plan per run, a frozen legacy pointer, and a
pointer written compare-and-swap. gitany is a fake that records each call."""

from __future__ import annotations

import json
import sys
from pathlib import Path

import pytest

pytestmark = pytest.mark.static

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))

import gitany_client  # noqa: E402
import publish_index  # noqa: E402


@pytest.fixture
def built(tmp_path):
    (tmp_path / "xim-index-abc1234.tar.gz").write_bytes(b"artifact\n")
    (tmp_path / "xim-index-abc1234.manifest.json").write_text(json.dumps({"index_version": "abc1234"}), encoding="utf-8")
    return tmp_path


def test_the_artifact_is_one_plan_of_ensured_releases_and_no_legacy_pointer(built, monkeypatch):
    plans, trims = [], []
    monkeypatch.setattr(publish_index.rolling, "trim", lambda *a, **k: trims.append(a))

    def mirror(path, *, execute, parallel=2, verify=False):
        plans.append(json.loads(Path(path).read_text()))
        return []

    monkeypatch.setattr(gitany_client, "mirror", mirror)
    assert publish_index.main(["artifact", "--version", "abc1234", "--dir", str(built)]) == 0
    plan = plans[0]
    # per platform: v<version> ensured, its files; latest ensured, the artifact
    releases = [(e["platform"], e["tag"]) for e in plan if not e["assets"]]
    # GitCode: the archive alone (its rolling release serves almost none of what it lists)
    assert releases == [("github", "vabc1234"), ("github", "latest"), ("gitcode", "vabc1234")]
    files = {(e["platform"], e["tag"]): [a["file"] for a in e["assets"]] for e in plan if e["assets"]}
    assert files[("github", "vabc1234")] == ["xim-index-abc1234.tar.gz", "xim-index-abc1234.manifest.json"]
    assert files[("github", "latest")] == ["xim-index-abc1234.tar.gz"]
    assert files[("gitcode", "vabc1234")] == ["xim-index-abc1234.tar.gz"]
    # the releases come first, one step each; every asset entry waits for its release's step
    releases_at = {(e["platform"], e["tag"]): i for i, e in enumerate(plan) if not e["assets"]}
    assert sorted(releases_at.values()) == list(range(len(releases_at)))
    for i, e in enumerate(plan):
        if e["assets"]:
            assert e["after"] == releases_at[(e["platform"], e["tag"])] != i
    # the legacy release-asset pointer is never uploaded (frozen)
    assert all(a["file"] != "xim-index-latest.json" for e in plan for a in e["assets"])
    assert (built / "xim-index-latest.json").is_file()
    assert trims and trims[0][1] == "latest"


def test_skip_gitcode_leaves_one_platform(built, monkeypatch):
    plans = []
    monkeypatch.setattr(publish_index.rolling, "trim", lambda *a, **k: None)
    monkeypatch.setattr(gitany_client, "mirror", lambda path, **k: plans.append(json.loads(Path(path).read_text())) or [])
    assert publish_index.main(["artifact", "--version", "abc1234", "--dir", str(built), "--skip-gitcode"]) == 0
    assert {e["platform"] for e in plans[0]} == {"github"}


def test_the_pointer_is_merged_and_written_at_the_sha_it_was_read(tmp_path, monkeypatch):
    (tmp_path / "xim-index-latest.json").write_text(json.dumps({"index_version": "new"}), encoding="utf-8")
    published = json.dumps({"format_version": 2, "indexes": {"awesome": {"index_version": "a1"}}})
    puts = []
    monkeypatch.setattr(gitany_client, "file_get", lambda host, repo, path, **k: {"sha": "s1", "text": published})

    def file_put(host, repo, path, source, message, *, expect_sha="", branch=""):
        puts.append((host, expect_sha, json.loads(Path(source).read_text())))
        return {"action": "updated"}

    monkeypatch.setattr(gitany_client, "file_put", file_put)
    assert publish_index.main(["pointers", "--dir", str(tmp_path), "--client-latest", "2026.12.4"]) == 0
    assert [(h, sha) for h, sha, _ in puts] == [("github.com", "s1"), ("gitcode.com", "s1")]
    doc = puts[0][2]
    assert set(doc["indexes"]) == {"xim", "awesome"}, "a sibling index keeps its key"


def test_a_pointer_that_moved_is_merged_again_and_one_that_cannot_be_written_fails(tmp_path, monkeypatch):
    (tmp_path / "xim-index-latest.json").write_text(json.dumps({"index_version": "new"}), encoding="utf-8")
    reads = []

    def file_get(host, repo, path, **k):
        reads.append(host)
        return {"sha": f"s{len(reads)}", "text": json.dumps({"format_version": 2, "indexes": {}})}

    def conflict(*a, **k):
        raise gitany_client.GitanyError("stale", kind="conflict", returncode=8)

    monkeypatch.setattr(gitany_client, "file_get", file_get)
    monkeypatch.setattr(gitany_client, "file_put", conflict)
    assert publish_index.main(["pointers", "--dir", str(tmp_path), "--skip-gitcode"]) == 1
    assert len(reads) == 3, "read again after each conflict, three times, then the step fails"


def test_an_unchanged_pointer_is_not_written(tmp_path, monkeypatch):
    (tmp_path / "xim-index-latest.json").write_text(json.dumps({"index_version": "same"}), encoding="utf-8")
    first = {}

    def file_get(host, repo, path, **k):
        return first.get(host)

    def file_put(host, repo, path, source, message, *, expect_sha="", branch=""):
        body = Path(source).read_text()
        first[host] = {"sha": gitany_client.git_blob_id(body.encode()), "text": body}
        return {"action": "created"}

    monkeypatch.setattr(gitany_client, "file_get", file_get)
    monkeypatch.setattr(gitany_client, "file_put", file_put)
    assert publish_index.main(["pointers", "--dir", str(tmp_path), "--skip-gitcode"]) == 0
    monkeypatch.setattr(gitany_client, "file_put", lambda *a, **k: pytest.fail("an unchanged pointer is written"))
    assert publish_index.main(["pointers", "--dir", str(tmp_path), "--skip-gitcode"]) == 0
