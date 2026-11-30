"""tun2socks metadata, isolation, and safe real-shim CLI verification.

Never create a TUN device, change routing/DNS, or require elevated privileges.
Windows tunnel operation needs a user-provided Wintun DLL; version/help do not.
"""
import os
from pathlib import Path
import re
import shutil
import subprocess

import pytest

from tests.lib.xpkg_parser import parse_xpkg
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
)
from tests.lib.platform_utils import under_test, xlings_home

PKG = "tun2socks"
PKG_FILE = "pkgs/t/tun2socks.lua"
VERSION = "2.7.0"
REPO = Path(__file__).resolve().parents[2]


def _run_xlings(*args):
    suffix = ".exe" if os.name == "nt" else ""
    binary = Path(xlings_home()) / "bin" / ("xlings" + suffix)
    command = str(binary) if binary.is_file() else shutil.which("xlings")
    assert command, "xlings is required for index and lifecycle checks"
    result = subprocess.run(
        [command, *args], capture_output=True, text=True, encoding="utf-8",
        errors="replace", timeout=180,
    )
    output = result.stdout + result.stderr
    assert result.returncode == 0 and "[error]" not in output.lower(), output
    return output


def _run_tun2socks(*args):
    suffix = ".exe" if os.name == "nt" else ""
    base = Path(xlings_home()) / "subos"
    subos = os.environ.get("XLINGS_TEST_SUBOS", "current")
    bindir = base / subos / "bin"
    if not bindir.is_dir() and subos == "current":
        bindir = base / "default" / "bin"
    shim = bindir / (PKG + suffix)
    assert shim.is_file(), f"Missing installed shim: {shim}"
    result = subprocess.run(
        [str(shim), *args], capture_output=True, text=True, encoding="utf-8",
        errors="replace", timeout=15,
    )
    assert result.returncode == 0, result.stdout + result.stderr
    return result.stdout + result.stderr


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_required_fields(self, meta):
        assert_required_fields(meta)

    @pytest.mark.static
    def test_valid_spec(self, meta):
        assert_valid_spec(meta)

    @pytest.mark.static
    def test_valid_type(self, meta):
        assert_valid_type(meta)

    @pytest.mark.static
    def test_no_typos(self):
        assert_no_typos(PKG_FILE)

    @pytest.mark.static
    def test_valid_xvm_node_kinds(self, meta):
        assert_valid_xvm_node_kinds(meta)

    @pytest.mark.static
    def test_config_registers_package_name(self, meta):
        assert_config_registers_package_name(meta)

    @pytest.mark.static
    def test_supported_platforms(self, meta):
        assert set(meta.platforms) == {"linux", "macosx", "windows"}


class TestIsolation:
    @pytest.mark.isolation
    def test_new_api(self):
        assert_uses_new_api(PKG_FILE)

    @pytest.mark.isolation
    def test_no_path_modification(self):
        assert_no_direct_path_modification(PKG_FILE)

    @pytest.mark.isolation
    def test_no_host_package_manager(self):
        assert_no_direct_pkg_manager(PKG_FILE)

    @pytest.mark.isolation
    def test_no_shell_profile_modification(self):
        assert_no_bashrc_modification(PKG_FILE)

    @pytest.mark.isolation
    def test_no_exec_xvm(self):
        assert_no_exec_xvm(PKG_FILE)


class TestIndex:
    @pytest.mark.index
    def test_register_recipe(self):
        _run_xlings("config", "--add-xpkg", str(REPO / PKG_FILE), "--agent")


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        output = _run_xlings("install", under_test(PKG), "--yes", "--agent")
        assert "installed" in output.lower(), output


class TestVerify:
    @pytest.mark.verify
    def test_version(self):
        version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        assert re.search(r"\btun2socks-" + re.escape(version) + r"\b", _run_tun2socks("--version"))

    @pytest.mark.verify
    def test_help_without_tunnel(self):
        output = _run_tun2socks("--help")
        for option in ("--device", "--proxy", "--interface", "--config", "--version"):
            assert option in output, output
        assert "Use this device" in output and "Use this proxy" in output, output
