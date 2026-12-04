"""termscp: package metadata, SubOS isolation, and safe CLI lifecycle checks."""
import re
import subprocess
from pathlib import Path

import pytest

from tests.lib.assertions import (
    assert_config_registers_package_name,
    assert_install_succeeds,
    assert_no_bashrc_modification,
    assert_no_direct_path_modification,
    assert_no_direct_pkg_manager,
    assert_no_exec_xvm,
    assert_no_typos,
    assert_required_fields,
    assert_uninstall_succeeds,
    assert_uses_new_api,
    assert_valid_spec,
    assert_valid_type,
    assert_valid_xvm_node_kinds,
    assert_xim_add_succeeds,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "termscp"
PKG_FILE = "pkgs/t/termscp.lua"
VERSION = "1.2.3"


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
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)


class TestIsolation:
    @pytest.mark.isolation
    def test_subos_boundary(self, meta):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        assert all(name.startswith(("xim.libxpkg.", "xim.pkgindex.")) for name in meta.imports)
        assert not re.search(r"\b(?:path\.|os\.host\(|is_host\(|raise\(|try\s*\{)", meta.raw_content)


class TestIndex:
    @pytest.mark.index
    def test_registration(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test(PKG, VERSION))


class TestVerify:
    @pytest.mark.verify
    @pytest.mark.parametrize("argument,expected", [("--version", VERSION), ("--help", "Usage")])
    def test_cli(self, argument, expected):
        # Never launch the interactive client or its self-updater during tests.
        result = subprocess.run(
            ["termscp", argument], capture_output=True, text=True, timeout=15,
        )
        assert result.returncode == 0, result.stdout + result.stderr
        assert expected in result.stdout + result.stderr

    @pytest.mark.verify
    def test_uninstall(self):
        assert_uninstall_succeeds(under_test(PKG, VERSION))
        subos = Path(xlings_home()) / "subos"
        assert not list(subos.glob("*/bin/termscp"))
