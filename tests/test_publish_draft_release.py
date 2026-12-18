"""tools/res/publish_draft_release.py local checks."""
import hashlib
import importlib.util
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def _load():
    path = ROOT / "tools/res/publish_draft_release.py"
    spec = importlib.util.spec_from_file_location("publish_draft_release", path)
    mod = importlib.util.module_from_spec(spec)
    sys.modules[spec.name] = mod
    spec.loader.exec_module(mod)
    return mod


draft = _load()


def _make_assets(tmp_path):
    assets = tmp_path / "dist"
    assets.mkdir()
    archive = assets / "llvm-dev-23.1.3-windows-x86_64.zip"
    archive.write_bytes(b"archive-bytes")
    digest = hashlib.sha256(b"archive-bytes").hexdigest()
    (assets / (archive.name + ".sha256")).write_text(f"{digest}  {archive.name}\n",
                                                     encoding="utf-8")
    return assets, archive, digest


def test_find_assets_requires_matching_sidecar(tmp_path):
    assets, archive, digest = _make_assets(tmp_path)
    found = draft.find_assets(assets)
    assert archive in found
    assert {p.name for p in found} == {archive.name, archive.name + ".sha256"}

    (assets / (archive.name + ".sha256")).write_text(
        "0" * 64 + "  " + archive.name + "\n", encoding="utf-8")
    try:
        draft.find_assets(assets)
    except ValueError as exc:
        assert "does not match its sidecar" in str(exc)
    else:
        raise AssertionError("a mismatched sidecar must fail")


def test_find_assets_requires_a_sidecar(tmp_path):
    assets = tmp_path / "dist"
    assets.mkdir()
    (assets / "thing.tar.gz").write_bytes(b"bytes")
    try:
        draft.find_assets(assets)
    except ValueError as exc:
        assert "no .sha256 sidecar" in str(exc)
    else:
        raise AssertionError("a missing sidecar must fail")


def test_main_rejects_non_review_or_final_tag():
    assert draft.main(["--assets", "/nonexistent", "--repo", "xlings-res/llvm-dev",
                       "--tag", "23.1.3", "--version", "23.1.3"]) == 2
    assert draft.main(["--assets", "/nonexistent", "--repo", "badrepo",
                       "--tag", "review-23.1.3", "--version", "23.1.3"]) == 2


def test_api_digest_strips_sha256_prefix():
    assert draft.api_digest({"digest": "sha256:abc"}) == "abc"
    assert draft.api_digest({}) == ""


def test_failure_detail_is_the_last_line_without_tokens():
    text = "gitany: step one\ngitany: GET https://api.github.com/x -> 404: Not Found with ghp_" + "a" * 30 + "\n\n"
    got = draft.failure_detail(text)
    assert "404: Not Found" in got and "ghp_" not in got and "\n" not in got
    assert draft.failure_detail("") == ""


def test_diagnose_reports_what_the_credential_sees(monkeypatch):
    import json
    import subprocess as sp

    rows = [{"tag": "untagged-1", "name": "review-x", "draft": True},
            {"tag": "23.1.3", "name": "23.1.3", "draft": False}]

    def fake_run(cmd, **kw):
        if "--version" in cmd:
            return sp.CompletedProcess(cmd, 0, stdout="2026.12.6.2\n", stderr="")
        return sp.CompletedProcess(cmd, 0, stdout=json.dumps({"data": rows}), stderr="")

    monkeypatch.setattr(draft.subprocess, "run", fake_run)
    out = draft.diagnose("o/r", "review-x")
    assert out[0] == "gitany 2026.12.6.2"
    assert "2 visible, 1 draft" in out[1]
    assert any("match: tag=untagged-1" in line and "draft=True" in line for line in out)


def _rows(*specs):
    return [{"tag": tag, "name": name, "draft": isdraft} for tag, name, isdraft in specs]


def test_find_draft_matches_the_name_not_the_rewritten_tag(monkeypatch):
    monkeypatch.setattr(draft, "list_releases", lambda target: _rows(
        ("untagged-6e2f", "review-x", True), ("23.1.3", "23.1.3", False)))
    found = draft.find_draft("github.com/o/r", "review-x")
    assert found["tag"] == "untagged-6e2f"
    monkeypatch.setattr(draft, "list_releases", lambda target: _rows(("23.1.3", "23.1.3", False)))
    assert draft.find_draft("github.com/o/r", "review-x") is None


def test_find_draft_refuses_duplicates_and_a_published_release(monkeypatch):
    import pytest
    monkeypatch.setattr(draft, "list_releases", lambda target: _rows(
        ("untagged-1", "review-x", True), ("untagged-2", "review-x", True)))
    with pytest.raises(draft.GitanyFailure, match="2 draft releases"):
        draft.find_draft("github.com/o/r", "review-x")
    monkeypatch.setattr(draft, "list_releases", lambda target: _rows(("review-x", "review-x", False)))
    with pytest.raises(draft.GitanyFailure, match="published release"):
        draft.find_draft("github.com/o/r", "review-x")


def test_wait_for_draft_waits_for_the_list_to_catch_up(monkeypatch):
    import pytest
    answers = iter([None, None, {"tag": "untagged-9", "name": "review-x", "draft": True}])
    monkeypatch.setattr(draft, "find_draft", lambda target, tag: next(answers))
    monkeypatch.setattr(draft.time, "sleep", lambda s: None)
    assert draft.wait_for_draft("t", "review-x")["tag"] == "untagged-9"
    monkeypatch.setattr(draft, "find_draft", lambda target, tag: None)
    with pytest.raises(draft.GitanyFailure, match="not listed"):
        draft.wait_for_draft("t", "review-x", tries=2)


def test_main_creates_once_then_addresses_the_draft_by_its_real_tag(tmp_path, monkeypatch):
    assets, archive, digest = _make_assets(tmp_path)
    calls = []
    state = {"drafts": []}

    def fake_run(args, *, check=True):
        import subprocess as sp
        calls.append(args)
        verb = args[2:4]
        if verb == ["release", "create"]:
            state["drafts"] = [{"tag": "untagged-77", "name": args[4], "draft": True}]
        return sp.CompletedProcess(args, 0, stdout="{}", stderr="")

    monkeypatch.setattr(draft, "run_gitany", fake_run)
    monkeypatch.setattr(draft, "list_releases", lambda target: list(state["drafts"]))
    monkeypatch.setattr(draft, "verify_uploaded", lambda repo, tag, local: calls.append(["verify", tag]))
    argv = ["--assets", str(assets), "--repo", "o/r", "--tag", "review-x", "--version", "1"]
    assert draft.main(argv) == 0
    assert [c[3] for c in calls if c[2:3] == ["release"]] == ["create"]
    uploads = [c for c in calls if c[2:4] == ["asset", "upload"]]
    assert uploads and all(c[-1] == "untagged-77" for c in uploads)
    assert ["verify", "untagged-77"] in calls

    calls.clear()
    assert draft.main(argv) == 0   # the second run finds the draft: an edit, no new draft
    assert [c[3] for c in calls if c[2:3] == ["release"]] == ["edit"]
