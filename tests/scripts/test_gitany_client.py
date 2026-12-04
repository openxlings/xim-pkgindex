"""The gitany adapter keeps credentials out of argv/logs and the plan shape stable."""

from __future__ import annotations

import json
import sys
from pathlib import Path

import pytest

pytestmark = pytest.mark.static

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))

import gitany_client  # noqa: E402


FAKE = """#!/usr/bin/env python3
import json, os, sys
args = sys.argv[1:]
with open(os.environ["ARGV_FILE"], "w", encoding="utf-8") as out:
    json.dump(args, out)
mode = os.environ.get("FAKE_MODE", "ok")
if mode == "missing":
    print(json.dumps({"data": None, "error": {"exit": 7, "http": 404,
          "kind": "not_found", "message": "GET missing -> 404"}}))
    sys.exit(7)
if mode == "token":
    print("access_token=abc123", file=sys.stderr)
    sys.exit(5)
if mode == "hang":
    import time
    time.sleep(30)
print(json.dumps({"data": {"ok": True}}))
"""


@pytest.fixture
def fake_gitany(tmp_path, monkeypatch):
    binary = tmp_path / "gitany"
    binary.write_text(FAKE, encoding="utf-8")
    binary.chmod(0o755)
    argv = tmp_path / "argv.json"
    monkeypatch.setenv("GITANY", str(binary))
    monkeypatch.setenv("ARGV_FILE", str(argv))
    monkeypatch.delenv("GITHUB_ACTIONS", raising=False)
    return argv


def test_missing_repo_is_false_not_an_error(fake_gitany, monkeypatch):
    monkeypatch.setenv("FAKE_MODE", "missing")
    assert gitany_client.repo_exists("github.com", "xlings-res", "missing") is False


def test_repo_create_has_no_token_and_is_idempotent(fake_gitany):
    gitany_client.repo_create("gitcode.com", "xlings-res-3", "ffuf", "mirror")
    args = json.loads(fake_gitany.read_text())
    assert args[:3] == ["--json", "-R", "gitcode.com/xlings-res-3/ffuf"]
    assert "repo" in args and "create" in args
    assert args[args.index("--on-exists") + 1] == "skip"
    assert not any("abc123" in a for a in args)


def test_error_message_is_redacted(fake_gitany, monkeypatch):
    monkeypatch.setenv("FAKE_MODE", "token")
    with pytest.raises(gitany_client.GitanyError) as caught:
        gitany_client.repo_create("gitcode.com", "xlings-res-3", "ffuf", "mirror")
    assert "abc123" not in str(caught.value)
    assert caught.value.returncode == 5


def test_mirror_plan_ensures_the_release_then_uploads_both_platforms_and_dedupes(tmp_path):
    payload = tmp_path / "foo.tar.gz"
    payload.write_bytes(b"payload")
    sidecar = tmp_path / "foo.tar.gz.sha256"
    sidecar.write_text("ignored  foo.tar.gz\n", encoding="utf-8")
    manifest = {
        "version": "1.2.3",
        "assets": [
            {"os": "linux", "arch": "x86_64", "path": str(payload),
             "sha256": "a" * 64, "sidecar_path": str(sidecar)},
            {"os": "linux", "arch": "aarch64", "path": str(payload),
             "sha256": "a" * 64, "sidecar_path": str(sidecar)},
        ],
    }
    plan = gitany_client.mirror_plan(manifest, "xlings-res/foo", "xlings-res-2/foo")
    # the releases first (one step each), then each one's assets waiting for its step
    assert [(e["platform"], len(e["assets"]), e.get("after")) for e in plan] == [
        ("github", 0, None), ("gitcode", 0, None), ("github", 2, 0), ("gitcode", 2, 1)]
    assert [(e["org"], e["repo"]) for e in plan] == [
        ("xlings-res", "foo"), ("xlings-res-2", "foo"), ("xlings-res", "foo"), ("xlings-res-2", "foo")]
    for index, entry in enumerate(plan):
        assert entry.get("after") != index, "gitany refuses an after equal to its own entry's index"
    for entry in plan[2:]:
        names = [Path(asset["file"]).name for asset in entry["assets"]]
        assert names == ["foo.tar.gz", "foo.tar.gz.sha256"]
        assert entry["assets"][0]["sha256"] == "a" * 64
        assert entry["assets"][0]["path"].endswith("foo.tar.gz")


def test_mirror_plan_github_only(tmp_path):
    payload = tmp_path / "foo.tar.gz"
    payload.write_bytes(b"payload")
    manifest = {"version": "1.2.3", "assets": [{"path": str(payload), "sha256": "a" * 64}]}
    plan = gitany_client.mirror_plan(manifest, "xlings-res/foo", None)
    assert {entry["platform"] for entry in plan} == {"github"}


def test_a_call_that_never_returns_is_a_timeout(fake_gitany, monkeypatch):
    monkeypatch.setenv("FAKE_MODE", "hang")
    with pytest.raises(gitany_client.GitanyError) as caught:
        gitany_client._run(["repo", "get"], timeout=1)
    assert caught.value.kind == "timeout"
    assert caught.value.record() == {"kind": "timeout", "exit": 5, "http": None}


def test_the_blob_id_is_git_s():
    # `git hash-object` of "hello\n"
    assert gitany_client.git_blob_id(b"hello\n") == "ce013625030ba8dba906f756967f9e9ca394464a"


def test_a_failed_plan_is_an_error_with_the_failed_step_s_kind(fake_gitany, monkeypatch, tmp_path):
    def fake_run(args, *, check=True, json_mode=True, timeout=0):
        steps = [{"op": "release.create", "ok": True, "result": "ensured", "target": {"tag": "v1"}},
                 {"op": "asset.upload", "ok": False, "file": "a.tar.gz", "result": "failed",
                  "error": {"kind": "conflict", "http": 0, "message": "other bytes"}}]
        return gitany_client.Answer(8, {"steps": steps}, {}, "", "")

    monkeypatch.setattr(gitany_client, "_run", fake_run)
    with pytest.raises(gitany_client.GitanyError) as caught:
        gitany_client.mirror(tmp_path / "plan.json", execute=True)
    assert caught.value.kind == "conflict"
    assert caught.value.returncode == 8
    assert "asset.upload a.tar.gz: conflict" in str(caught.value)


def test_a_dispatch_and_a_cancel_say_yes_and_carry_no_credential(fake_gitany):
    # gitany refuses both off a terminal without --yes (exit 2, before any request)
    gitany_client.workflow_start("github.com", "acme/index", "ci.yml", "auto/bump-xim-foo",
                                 {"base_sha": "b" * 40, "head_sha": "a" * 40})
    args = json.loads(fake_gitany.read_text())
    assert args[args.index("start") - 1:args.index("start") + 1] == ["workflow", "start"]
    assert args[args.index("--ref") + 1] == "auto/bump-xim-foo" and "--yes" in args
    assert args[-2:] == ["base_sha=" + "b" * 40, "head_sha=" + "a" * 40]
    gitany_client.run_cancel("github.com", "acme/index", "99")
    assert json.loads(fake_gitany.read_text())[-4:] == ["run", "cancel", "99", "--yes"]


def test_run_list_names_only_the_filters_given(fake_gitany):
    gitany_client.run_list("github.com", "acme/index", workflow="ci.yml", branch="auto/bump-xim-foo")
    args = json.loads(fake_gitany.read_text())
    assert args[args.index("run"):] == ["run", "list", "-L", "100", "--workflow", "ci.yml",
                                        "--branch", "auto/bump-xim-foo"]


def test_branch_create_points_at_the_commit(fake_gitany):
    gitany_client.branch_create("github.com", "acme/index", "auto/update-state", "a" * 40)
    args = json.loads(fake_gitany.read_text())
    assert args[1:] == ["-R", "github.com/acme/index", "branch", "create", "auto/update-state", "--ref", "a" * 40]
