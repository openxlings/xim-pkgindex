"""trzsz-go suite: isolated lifecycle and offline command-line verification."""
import json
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

PKG = "trzsz-go"
PKG_FILE = "pkgs/t/trzsz-go.lua"
VERSION = "1.2.0"
TOOLS = ("trz", "tsz", "trzsz")


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_metadata(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert meta.spec == "2"
        assert meta.name == PKG
        assert set(meta.programs) == set(TOOLS)
        assert set(meta.platforms) == {"linux", "macosx", "windows"}
        assert_no_typos(PKG_FILE)
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)


class TestIsolation:
    @pytest.mark.isolation
    def test_subos_boundary(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)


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
    @pytest.mark.parametrize("tool", TOOLS)
    @pytest.mark.parametrize("argument,expected", [
        ("--version", VERSION), ("--help", "usage:"),
    ])
    def test_cli(self, tool, argument, expected):
        result = subprocess.run(
            [tool, argument], capture_output=True, text=True, timeout=15,
        )
        output = result.stdout + result.stderr
        assert result.returncode == 0, output
        assert tool in output
        assert expected in output

    @pytest.mark.verify
    def test_package_is_group_without_phantom_shim(self):
        subos = Path(xlings_home()) / "subos"
        assert not list(subos.glob("*/bin/trzsz-go"))
        assert not list(subos.glob("*/bin/trzsz-go.exe"))
        for tool in TOOLS:
            assert list(subos.glob(f"*/bin/{tool}")) or list(subos.glob(f"*/bin/{tool}.exe"))

    @pytest.mark.verify
    def test_uninstall(self):
        assert_uninstall_succeeds(under_test(PKG, VERSION))
        subos = Path(xlings_home()) / "subos"
        for tool in (*TOOLS, PKG):
            assert not list(subos.glob(f"*/bin/{tool}"))
            assert not list(subos.glob(f"*/bin/{tool}.exe"))
        for config in subos.glob("*/.xlings.json"):
            workspace = json.loads(config.read_text(encoding="utf-8")).get("workspace") or {}
            assert not (set(TOOLS) | {PKG}) & workspace.keys()
