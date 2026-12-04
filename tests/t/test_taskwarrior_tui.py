"""Package metadata, isolation, and local index coverage for Taskwarrior TUI."""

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
)
from tests.lib.xpkg_parser import parse_xpkg

PKG_FILE = "pkgs/t/taskwarrior-tui.lua"


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


@pytest.mark.static
def test_metadata(meta):
    assert_required_fields(meta)
    assert_valid_spec(meta)
    assert_valid_type(meta)
    assert_no_typos(PKG_FILE)
    assert meta.name == "taskwarrior-tui"
    assert meta.spec == "2"
    assert meta.programs == ["taskwarrior-tui"]
    assert set(meta.platforms) == {"linux"}
    assert meta.has_xvm_enable


@pytest.mark.static
def test_lifecycle_contract(meta):
    assert meta.has_installed and meta.has_install
    assert meta.has_config and meta.has_uninstall
    assert_config_registers_package_name(meta)
    assert_valid_xvm_node_kinds(meta)


@pytest.mark.isolation
def test_subos_isolation():
    assert_no_exec_xvm(PKG_FILE)
    assert_no_bashrc_modification(PKG_FILE)
    assert_no_direct_path_modification(PKG_FILE)
    assert_no_direct_pkg_manager(PKG_FILE)
    assert_uses_new_api(PKG_FILE)


@pytest.mark.isolation
def test_runtime_api_boundary(meta):
    assert set(meta.imports) == {"xim.libxpkg.pkginfo", "xim.libxpkg.xvm"}


@pytest.mark.index
def test_index_registration(tmp_path, monkeypatch):
    monkeypatch.setenv("XLINGS_HOME", str(tmp_path / "xlings"))
    assert_xim_add_succeeds(PKG_FILE)