"""Supabase metadata, isolation, and real offline project creation."""
import os
from pathlib import Path
import re
import shutil
import subprocess

import pytest

from tests.lib.xpkg_parser import parse_xpkg
from tests.lib.assertions import (
    assert_required_fields, assert_valid_spec, assert_valid_type,
    assert_no_typos, assert_config_registers_package_name,
    assert_valid_xvm_node_kinds, assert_no_exec_xvm,
    assert_no_bashrc_modification, assert_no_direct_path_modification,
    assert_uses_new_api, assert_no_direct_pkg_manager, assert_xvm_registered,
)
from tests.lib.platform_utils import under_test, xlings_home

PKG = "supabase"
PKG_FILE = "pkgs/s/supabase.lua"
VERSION = "3.5.0"
REPO = Path(__file__).resolve().parents[2]


def _xlings(*args):
    suffix = ".exe" if os.name == "nt" else ""
    binary = Path(xlings_home()) / "bin" / ("xlings" + suffix)
    command = str(binary) if binary.is_file() else shutil.which("xlings")
    assert command, "xlings is required"
    result = subprocess.run([command, *args], capture_output=True, text=True,
                            encoding="utf-8", errors="replace", timeout=240)
    output = result.stdout + result.stderr
    assert result.returncode == 0 and "[error]" not in output.lower(), output
    return output


@pytest.mark.static
def test_metadata():
    meta = parse_xpkg(PKG_FILE)
    assert_required_fields(meta)
    assert_valid_spec(meta)
    assert meta.spec == "2"
    assert_valid_type(meta)
    assert_no_typos(PKG_FILE)
    assert_config_registers_package_name(meta)
    assert_valid_xvm_node_kinds(meta)
    assert set(meta.platforms) == {"linux", "macosx", "windows"}


@pytest.mark.isolation
def test_isolation():
    for check in (assert_no_exec_xvm, assert_no_bashrc_modification,
                  assert_no_direct_path_modification, assert_uses_new_api,
                  assert_no_direct_pkg_manager):
        check(PKG_FILE)
    source = (REPO / PKG_FILE).read_text(encoding="utf-8")
    assert not re.search(r'\b(?:path\.|is_host\(|os\.host\(|raise\()', source)


@pytest.mark.index
def test_index_registration():
    _xlings("config", "--add-xpkg", str(REPO / PKG_FILE), "--agent")


@pytest.mark.lifecycle
def test_install():
    _xlings("install", under_test(PKG, os.environ.get("XLINGS_TEST_VERSION", VERSION)),
            "--yes", "--agent")


@pytest.fixture
def run_supabase(tmp_path):
    suffix = ".exe" if os.name == "nt" else ""
    base = Path(xlings_home()) / "subos"
    subos = os.environ.get("XLINGS_TEST_SUBOS", "current")
    bindir = base / subos / "bin"
    if not bindir.is_dir() and subos == "current":
        bindir = base / "default" / "bin"
    shim = bindir / (PKG + suffix)
    assert shim.is_file(), f"Missing installed shim: {shim}"
    home = tmp_path / "isolated-home"
    home.mkdir()
    env = os.environ.copy()
    # Disable all optional network activity and redirect CLI state away from HOME.
    env.update(HOME=str(home), USERPROFILE=str(home), SUPABASE_HOME=str(home / ".supabase"),
               DO_NOT_TRACK="1", SUPABASE_TELEMETRY_DISABLED="1",
               SUPABASE_NO_UPDATE_NOTIFIER="1")
    env.pop("SUPABASE_ACCESS_TOKEN", None)
    env.pop("SUPABASE_WORKDIR", None)

    def run(*args):
        result = subprocess.run([str(shim), *args], cwd=tmp_path, env=env,
                                capture_output=True, text=True, encoding="utf-8",
                                errors="replace", timeout=30)
        assert result.returncode == 0, result.stdout + result.stderr
        return result.stdout
    return run


@pytest.mark.verify
def test_version(run_supabase):
    assert os.environ.get("XLINGS_TEST_VERSION", VERSION) in run_supabase("--version")


@pytest.mark.verify
def test_registration(monkeypatch):
    if not os.environ.get("XLINGS_TEST_SUBOS"):
        monkeypatch.setenv("XLINGS_TEST_SUBOS", "current")
    assert_xvm_registered(PKG)


@pytest.mark.verify
def test_offline_project_and_migration(run_supabase, tmp_path):
    run_supabase("init")
    config = tmp_path / "supabase" / "config.jsonc"
    assert config.is_file()
    text = config.read_text(encoding="utf-8")
    assert re.search(r'"project_id"\s*:\s*"' + re.escape(tmp_path.name) + r'"', text)
    assert '"schemas": ["public", "graphql_public"]' in text
    run_supabase("migration", "new", "offline_smoke")
    migrations = list((tmp_path / "supabase" / "migrations").glob("*_offline_smoke.sql"))
    assert len(migrations) == 1
    assert re.fullmatch(r"\d{14}_offline_smoke\.sql", migrations[0].name)
    assert migrations[0].read_text(encoding="utf-8") == ""
    assert config.read_text(encoding="utf-8") == text
    assert not (tmp_path / "supabase" / ".temp" / "cli-latest").exists()
