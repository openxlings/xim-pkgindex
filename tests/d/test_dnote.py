"""Dnote CLI metadata, isolation and offline SQLite note lifecycle."""
import json
import os
from pathlib import Path
import shutil
import subprocess

import pytest

from tests.lib.assertions import (
    assert_config_registers_package_name,
    assert_no_bashrc_modification,
    assert_no_direct_path_modification,
    assert_no_direct_pkg_manager,
    assert_no_exec_xvm,
    assert_no_typos,
    assert_required_fields,
    assert_uses_new_api,
    assert_valid_spec,
    assert_valid_type,
    assert_valid_xvm_node_kinds,
    assert_xim_add_succeeds,
    assert_install_succeeds,
    assert_xvm_registered,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "dnote"
PKG_FILE = "pkgs/d/dnote.lua"
VERSION = "0.19.0"
ROOT = Path(__file__).resolve().parents[2]


def _shim():
    base = Path(xlings_home()) / "subos"
    subos = os.environ.get("XLINGS_TEST_SUBOS", "current")
    bindir = base / subos / "bin"
    if not bindir.is_dir() and subos == "current":
        bindir = base / "default" / "bin"
    shim = bindir / (PKG + (".exe" if os.name == "nt" else ""))
    assert shim.is_file(), f"Missing xvm shim: {shim}"
    return shim


def _run(*args, env=None, expected=0):
    result = subprocess.run(
        [str(_shim()), *args], env=env, capture_output=True, text=True,
        encoding="utf-8", errors="replace", timeout=20,
    )
    assert result.returncode == expected, result.stdout + result.stderr
    return result.stdout


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_metadata(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_no_typos(PKG_FILE)

    @pytest.mark.static
    def test_lua_syntax(self):
        lua = shutil.which("lua5.4") or shutil.which("lua")
        assert lua, "Lua is required for recipe syntax validation"
        subprocess.run(
            [lua, "-e", "assert(loadfile(arg[1]))", "-", str(ROOT / PKG_FILE)],
            input="", capture_output=True, text=True, check=True, timeout=10,
        )

    @pytest.mark.static
    def test_registration_contract(self, meta):
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)


class TestIsolation:
    @pytest.mark.isolation
    def test_no_exec_xvm(self):
        assert_no_exec_xvm(PKG_FILE)

    @pytest.mark.isolation
    def test_no_profile_changes(self):
        assert_no_bashrc_modification(PKG_FILE)

    @pytest.mark.isolation
    def test_no_path_changes(self):
        assert_no_direct_path_modification(PKG_FILE)

    @pytest.mark.isolation
    def test_no_host_package_manager(self):
        assert_no_direct_pkg_manager(PKG_FILE)

    @pytest.mark.isolation
    def test_supported_api(self):
        assert_uses_new_api(PKG_FILE)


class TestIndex:
    @pytest.mark.index
    def test_registration(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test(PKG))
        assert _shim().is_file()


class TestVerify:
    @pytest.mark.verify
    def test_version(self):
        assert os.environ.get("XLINGS_TEST_VERSION", VERSION) in _run("version")

    @pytest.mark.verify
    def test_xvm_registration(self, monkeypatch):
        if not os.environ.get("XLINGS_TEST_SUBOS"):
            monkeypatch.setenv("XLINGS_TEST_SUBOS", _shim().parent.parent.name)
        assert_xvm_registered(PKG)

    @pytest.mark.verify
    def test_offline_note_lifecycle(self, tmp_path):
        env = os.environ.copy()
        for name, directory in {
            "HOME": tmp_path / "home",
            "USERPROFILE": tmp_path / "home",
            "XDG_CONFIG_HOME": tmp_path / "config",
            "XDG_DATA_HOME": tmp_path / "data",
            "XDG_CACHE_HOME": tmp_path / "cache",
            "APPDATA": tmp_path / "appdata",
            "LOCALAPPDATA": tmp_path / "localappdata",
        }.items():
            directory.mkdir(exist_ok=True)
            env[name] = str(directory)
        # Keep xlings routing in this test's isolated home even when HOME changes.
        env["XLINGS_HOME"] = xlings_home()
        db = str(tmp_path / "notes.db")

        def note(*args, expected=0):
            return _run("--dbPath", db, *args, env=env, expected=expected)

        note("config", "set", "enableUpgradeCheck", "false")
        body = "offline note: SQLite preserves café and 日本語"
        added = json.loads(note("add", "acceptance", "-c", body, "--json"))
        note_id = str(added["id"])
        assert added["book"] == "acceptance" and added["body"] == body
        listed = json.loads(note("view", "acceptance", "--json"))
        assert [(n["id"], n["body"]) for n in listed] == [(added["id"], body)]
        assert note("view", note_id, "--content-only") == body
        edited_body = "edited offline note: persistent SQLite content"
        edited = json.loads(note("edit", note_id, "-c", edited_body, "--json"))
        assert edited["id"] == added["id"] and edited["body"] == edited_body
        assert note("view", note_id, "--content-only") == edited_body
        removed = json.loads(note("delete", note_id, "--yes", "--json"))
        assert removed["id"] == added["id"] and removed["body"] == edited_body
        assert json.loads(note("view", "acceptance", "--json")) == []
        note("view", note_id, "--content-only", expected=3)
        assert Path(db).is_file()
