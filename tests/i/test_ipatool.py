"""Credential-free tests for the ipatool App Store CLI."""
import json
import os
from pathlib import Path
import subprocess

import pytest

from tests.lib.xpkg_parser import parse_xpkg
from tests.lib.assertions import (
    assert_config_registers_package_name,
    assert_install_succeeds,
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
)
from tests.lib.platform_utils import skip_if_not, under_test, xlings_home

PKG = "ipatool"
PKG_FILE = "pkgs/i/ipatool.lua"


class TestStatic:
    @pytest.mark.static
    def test_metadata(self):
        meta = parse_xpkg(PKG_FILE)
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)
        assert_no_typos(PKG_FILE)


class TestIsolation:
    @pytest.mark.isolation
    def test_isolation(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)


class TestIndex:
    @pytest.mark.index
    def test_register(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test(PKG))


def _run(tmp_path, *args):
    root = Path(xlings_home()) / "subos"
    scope = os.environ.get("XLINGS_TEST_SUBOS", "current")
    bindir = root / scope / "bin"
    if not bindir.is_dir():
        bindir = root / "default" / "bin"
    exe = bindir / ("ipatool.exe" if os.name == "nt" else "ipatool")
    assert exe.is_file(), f"Missing installed shim: {exe}"
    env = os.environ.copy()
    # No real home, session cookie storage or Linux Secret Service connection.
    env.update({
        "HOME": str(tmp_path),
        "USERPROFILE": str(tmp_path),
        "HOMEDRIVE": tmp_path.drive,
        "HOMEPATH": str(tmp_path)[len(tmp_path.drive):],
        "XDG_STATE_HOME": str(tmp_path / "state"),
        "XDG_DATA_HOME": str(tmp_path / "data"),
        "DBUS_SESSION_BUS_ADDRESS": f"unix:path={tmp_path / 'no-session-bus'}",
    })
    return subprocess.run(
        [str(exe), *args], env=env, cwd=tmp_path, stdin=subprocess.DEVNULL,
        capture_output=True, text=True, encoding="utf-8", timeout=20,
    )


class TestVerify:
    @pytest.mark.verify
    def test_version(self, tmp_path):
        result = _run(tmp_path, "--version")
        assert result.returncode == 0, result.stdout + result.stderr
        version = os.environ.get("XLINGS_TEST_VERSION", "2.8.1")
        assert f"ipatool version {version}" in result.stdout
        assert not (tmp_path / "state").exists()

    @pytest.mark.verify
    def test_download_help(self, tmp_path):
        # Help bypasses initialization, including the macOS system keychain.
        result = _run(tmp_path, "download", "--help")
        assert result.returncode == 0, result.stdout + result.stderr
        assert "--bundle-identifier" in result.stdout
        assert "--external-version-id" in result.stdout
        assert "--platform" in result.stdout
        assert not (tmp_path / "state").exists()

    @pytest.mark.verify
    @skip_if_not("linux")
    def test_download_requires_identifier_before_account_access(self, tmp_path):
        # Linux falls back to its empty temporary file keyring with DBus disabled.
        # macOS is intentionally excluded: initialization opens its system keychain.
        result = _run(tmp_path, "download", "--non-interactive", "--format", "json")
        assert result.returncode == 1, result.stdout + result.stderr
        record = json.loads(result.stdout)
        assert record["success"] is False
        assert record["error"] == "either the app ID or the bundle identifier must be specified"
        assert not list((tmp_path / "state").rglob("*.json"))
