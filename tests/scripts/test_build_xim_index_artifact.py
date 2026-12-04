#!/usr/bin/env python3
"""A published index version is the immutable artifact+manifest pair.

The build reuses the published tarball for a version, so it must reuse its
manifest too: regenerating generated_at made an otherwise idempotent republish
fail as a conflicting asset (2026-12-04, sub-index v45dfd93).
"""
import json
import os
from pathlib import Path
import shutil
import subprocess

ROOT = Path(__file__).resolve().parents[2]
BUILD = ROOT / "tools/build_xim_index_artifact.sh"
VERSION = "2026.12.4.1"
BASE = f"xim-index-{VERSION}"


def make_source(tmp_path):
    src = tmp_path / "src"
    (src / "pkgs" / "a").mkdir(parents=True)
    (src / "pkgs" / "a" / "a.lua").write_text('package = { name = "a" }\n', encoding="utf-8")
    (src / "xim-indexrepos.lua").write_text("return {}\n", encoding="utf-8")
    return src


def build(src, out, **env):
    merged = os.environ.copy()
    merged.update(env)
    return subprocess.run(
        ["bash", str(BUILD), "--version", VERSION, "--out", str(out), "--src", str(src)],
        capture_output=True, text=True, env=merged)


def publish_pair(tmp_path, out):
    """Copy a built pair into the release layout the build reads on reuse."""
    release = tmp_path / "releases" / f"v{VERSION}"
    release.mkdir(parents=True)
    shutil.copy(out / f"{BASE}.tar.gz", release)
    shutil.copy(out / f"{BASE}.manifest.json", release)
    return release


def test_reuse_keeps_the_published_manifest_bytes(tmp_path):
    src = make_source(tmp_path)
    first = tmp_path / "first"
    result = build(src, first, XLINGS_INDEX_NO_REUSE="1")
    assert result.returncode == 0, result.stderr

    release = publish_pair(tmp_path, first)
    # Make a regenerated manifest unmistakably different, not just same-second.
    published = release / f"{BASE}.manifest.json"
    doc = json.loads(published.read_text(encoding="utf-8"))
    doc["generated_at"] = "2000-01-01T00:00:00Z"
    published.write_text(json.dumps(doc, indent=2) + "\n", encoding="utf-8")

    second = tmp_path / "second"
    result = build(src, second, XLINGS_INDEX_REUSE_BASE=(tmp_path / "releases").as_uri())
    assert result.returncode == 0, result.stderr
    assert "Reusing the artifact and manifest" in result.stdout

    assert (second / f"{BASE}.tar.gz").read_bytes() == (first / f"{BASE}.tar.gz").read_bytes()
    assert (second / f"{BASE}.manifest.json").read_bytes() == published.read_bytes()


def test_reuse_without_a_manifest_fails_instead_of_inventing_one(tmp_path):
    src = make_source(tmp_path)
    first = tmp_path / "first"
    assert build(src, first, XLINGS_INDEX_NO_REUSE="1").returncode == 0
    release = publish_pair(tmp_path, first)
    (release / f"{BASE}.manifest.json").unlink()

    result = build(src, tmp_path / "second",
                   XLINGS_INDEX_REUSE_BASE=(tmp_path / "releases").as_uri())
    assert result.returncode != 0
    assert "published artifact has no reusable manifest" in result.stderr


def test_reuse_rejects_a_manifest_for_different_bytes(tmp_path):
    src = make_source(tmp_path)
    first = tmp_path / "first"
    assert build(src, first, XLINGS_INDEX_NO_REUSE="1").returncode == 0
    release = publish_pair(tmp_path, first)
    manifest = release / f"{BASE}.manifest.json"
    doc = json.loads(manifest.read_text(encoding="utf-8"))
    doc["artifact"]["sha256"] = "0" * 64
    manifest.write_text(json.dumps(doc, indent=2) + "\n", encoding="utf-8")

    result = build(src, tmp_path / "second",
                   XLINGS_INDEX_REUSE_BASE=(tmp_path / "releases").as_uri())
    assert result.returncode != 0
    assert "published manifest does not describe the reused artifact" in result.stderr
