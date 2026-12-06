#!/usr/bin/env python3
"""Offline tests for tools/xpkg_ci.py after the gitany migration."""

import argparse
import importlib.util
import json
import sys
from pathlib import Path

import pytest

pytestmark = pytest.mark.isolation

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))
spec = importlib.util.spec_from_file_location("xpkg_ci", ROOT / "tools" / "xpkg_ci.py")
mod = importlib.util.module_from_spec(spec)
spec.loader.exec_module(mod)


def test_resolve_org_reuses_an_existing_overflow_project(monkeypatch):
    monkeypatch.setattr(mod.gitany_client, "repo_exists",
                        lambda host, org, name: org == "xlings-res-3")
    monkeypatch.setattr(mod.gitany_client, "repo_count", lambda host, org: 0)
    assert mod.resolve_gitcode_org("ffuf") == "xlings-res-3"


def test_resolve_org_honours_the_pinned_map(monkeypatch):
    monkeypatch.setattr(mod.gitany_client, "repo_exists",
                        lambda host, org, name: False)
    monkeypatch.setattr(mod.gitany_client, "repo_count", lambda host, org: 500)
    assert mod.resolve_gitcode_org("gitany") == "xlings-res-1"


def test_ensure_repos_creates_and_seeds_both_sides(monkeypatch):
    calls = []
    monkeypatch.setattr(mod.gitany_client, "repo_exists",
                        lambda host, org, name: False)
    monkeypatch.setattr(mod.gitany_client, "repo_create",
                        lambda host, org, name, desc: calls.append(("create", host, org, name)))
    monkeypatch.setattr(mod, "_seed_repo",
                        lambda host, repo, desc: calls.append(("seed", host, repo)))
    assert mod.ensure_mirror_repos("foo", "xlings-res/foo", "xlings-res-2/foo") is None
    assert calls == [
        ("create", "github.com", "xlings-res", "foo"),
        ("seed", "github.com", "xlings-res/foo"),
        ("create", "gitcode.com", "xlings-res-2", "foo"),
        ("seed", "gitcode.com", "xlings-res-2/foo"),
    ]


def test_ensure_repos_returns_a_redacted_quota_error(monkeypatch):
    def reject(*args):
        raise mod.gitany_client.GitanyError("quota access_token=abc123", kind="quota")

    monkeypatch.setattr(mod.gitany_client, "repo_exists", lambda *args: False)
    monkeypatch.setattr(mod.gitany_client, "repo_create", reject)
    problem = mod.ensure_mirror_repos("foo", "xlings-res/foo", "xlings-res-2/foo")
    assert problem is not None and "abc123" not in problem


def test_mirror_dry_run_prints_both_platforms(tmp_path, monkeypatch, capsys):
    payload = tmp_path / "foo.tar.gz"
    payload.write_bytes(b"payload")
    sidecar = tmp_path / "foo.tar.gz.sha256"
    sidecar.write_text("hash  foo.tar.gz\n", encoding="utf-8")
    manifest = tmp_path / "manifest.json"
    manifest.write_text(json.dumps({
        "format": 1, "package": "foo", "version": "1.0.0",
        "assets": [{"os": "linux", "arch": "x86_64", "filename": payload.name,
                    "size": 7, "sha256": "a" * 64, "source_url": "https://example.invalid/foo",
                    "path": str(payload), "sidecar_path": str(sidecar)}],
    }), encoding="utf-8")
    monkeypatch.setattr(mod, "resolve_gitcode_repo", lambda package: "xlings-res-2/foo")
    rc = mod.cmd_mirror(argparse.Namespace(manifest=str(manifest), execute=False,
                                           ensure_repos=False, skip_gitcode=False))
    assert rc == 0
    out = json.loads(capsys.readouterr().out)
    assert out["status"] == "dry-run"
    # per platform: the release ensured, then its assets (which wait for it)
    assert [(entry["org"], entry["repo"], bool(entry["assets"])) for entry in out["plan"]] == [
        ("xlings-res", "foo", False), ("xlings-res-2", "foo", False),
        ("xlings-res", "foo", True), ("xlings-res-2", "foo", True)]


def test_mirror_execute_requires_existing_repos(tmp_path, monkeypatch):
    payload = tmp_path / "foo.tar.gz"
    payload.write_bytes(b"payload")
    manifest = tmp_path / "manifest.json"
    manifest.write_text(json.dumps({
        "format": 1, "package": "foo", "version": "1.0.0",
        "assets": [{"os": "linux", "arch": "x86_64", "filename": payload.name,
                    "size": 7, "sha256": "a" * 64, "source_url": "https://example.invalid/foo",
                    "path": str(payload)}],
    }), encoding="utf-8")
    monkeypatch.setattr(mod, "resolve_gitcode_repo", lambda package: "xlings-res-2/foo")
    monkeypatch.setattr(mod.gitany_client, "repo_exists", lambda *args: False)
    rc = mod.cmd_mirror(argparse.Namespace(manifest=str(manifest), execute=True,
                                           ensure_repos=False, skip_gitcode=False))
    assert rc == 2

def test_mirror_dry_run_can_skip_gitcode(tmp_path, monkeypatch, capsys):
    payload = tmp_path / "foo.tar.gz"
    payload.write_bytes(b"payload")
    manifest = tmp_path / "manifest.json"
    manifest.write_text(json.dumps({
        "format": 1, "package": "foo", "version": "1.0.0",
        "assets": [{"os": "linux", "arch": "x86_64", "filename": payload.name,
                    "size": 7, "sha256": "a" * 64, "source_url": "https://example.invalid/foo",
                    "path": str(payload)}],
    }), encoding="utf-8")
    monkeypatch.setattr(mod, "resolve_gitcode_repo", lambda package: 1 / 0)
    rc = mod.cmd_mirror(argparse.Namespace(manifest=str(manifest), execute=False,
                                           ensure_repos=False, skip_gitcode=True))
    assert rc == 0
    out = json.loads(capsys.readouterr().out)
    assert {entry["platform"] for entry in out["plan"]} == {"github"}
    assert "gitcode_repo" not in out["plan"][0]


def test_a_field_quoted_in_a_comment_is_not_a_declaration(tmp_path):
    p = tmp_path / "quiet.lua"
    p.write_text(
        '-- not mirrored yet: the `ci = { mirror = true }` omission is deliberate\n'
        '--[[ repo = "https://example.invalid/wrong" ]]\n'
        'package = { name = "quiet", repo = "https://github.com/acme/quiet", '
        'description = "-- a dash pair in a string", xpm = { linux = {} } }\n',
        encoding="utf-8",
    )
    record = mod.inspect_package(p)
    assert record["mirror"] is False
    assert record["repo"] == "https://github.com/acme/quiet"
    assert "-- a dash pair" in mod.lua_code(p.read_text(encoding="utf-8"))
