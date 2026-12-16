import os
import re
from pathlib import Path

import pytest

from tests.lib.xpkg_parser import parse_xpkg
from tests.lib.assertions import (
    assert_config_registers_package_name,
    assert_no_bashrc_modification,
    assert_no_direct_path_modification,
    assert_no_direct_pkg_manager,
    assert_no_exec_xvm,
    assert_no_typos,
    assert_platform_supported,
    assert_xim_add_succeeds,
    assert_install_succeeds,
    assert_uninstall_succeeds,
    assert_command_output,
    assert_xvm_registered,
)
from tests.lib.platform_utils import skip_if_not, under_test

XPKG_PATH = Path(__file__).resolve().parents[2] / "pkgs" / "f" / "fastfetch.lua"


def test_fastfetch_static_checks():
    pkg = parse_xpkg(XPKG_PATH)
    assert pkg.name == "fastfetch"
    assert pkg.spec == "2"
    for plat in ("linux", "macosx", "windows"):
        assert_platform_supported(pkg, plat)
    assert_config_registers_package_name(pkg)
    assert_no_bashrc_modification(XPKG_PATH)
    assert_no_direct_path_modification(XPKG_PATH)
    assert_no_direct_pkg_manager(XPKG_PATH)
    assert_no_exec_xvm(XPKG_PATH)
    assert_no_typos(XPKG_PATH)


PKG = "fastfetch"


def _version():
    """The version under test: the candidate job's, else the xpkg's own `latest`."""
    v = os.environ.get("XLINGS_TEST_VERSION")
    if v:
        return v
    text = XPKG_PATH.read_text(encoding="utf-8")
    return re.search(r'\["latest"\] = \{ ref = "([^"]+)" \}', text).group(1)


def test_payload_root_is_found_not_assumed():
    # The Linux and macOS archives carry one top directory whose usr/bin holds
    # the programs; the hook must look for it. Pointing the shim at
    # <install_dir>/usr/bin alone made every run say "executable not found".
    text = XPKG_PATH.read_text(encoding="utf-8")
    assert "local function _root()" in text
    assert 'os.dirs(dir .. "/*")' in text


class TestIndex:
    @pytest.mark.index
    def test_xim_add(self):
        assert_xim_add_succeeds(str(XPKG_PATH))


class TestLifecycle:
    @pytest.mark.lifecycle
    @skip_if_not("linux")
    def test_install(self):
        assert_install_succeeds(under_test(PKG))


class TestVerify:
    # The programs run through their shims: before the payload root was found,
    # installing succeeded and every run failed.
    @pytest.mark.verify
    @skip_if_not("linux")
    def test_fastfetch_runs(self):
        assert_command_output("fastfetch --version", contains=_version())

    @pytest.mark.verify
    @skip_if_not("linux")
    def test_flashfetch_runs(self):
        # flashfetch takes no --version: it prints the system summary; what is
        # asserted is that the shim starts it and it exits 0.
        assert_command_output("flashfetch --logo none")

    @pytest.mark.verify
    @skip_if_not("linux")
    def test_xvm_registered(self):
        assert_xvm_registered(PKG)
