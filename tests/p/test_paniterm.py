import pytest

from tests.lib.assertions import (
    assert_no_bashrc_modification,
    assert_no_direct_path_modification,
    assert_no_direct_pkg_manager,
    assert_no_exec_xvm,
    assert_required_fields,
    assert_uses_new_api,
    assert_valid_spec,
    assert_valid_type,
    assert_xim_add_succeeds,
)
from tests.lib.xpkg_parser import parse_xpkg

PKG_FILE = "pkgs/p/paniterm.lua"


@pytest.mark.static
def test_portable_release():
    meta = parse_xpkg(PKG_FILE)
    assert_required_fields(meta)
    assert_valid_spec(meta)
    assert_valid_type(meta)
    assert meta.name == "paniterm"
    assert meta.namespace == "paniterm"
    assert meta.has_xvm_enable
    assert set(meta.platforms) == {'macosx', 'windows', 'linux'}
    content = meta.raw_content
    assert content.count('["latest"] = { ref = "0.2.10" }') == 3
    assert 'lib/ld-linux-x86-64.so.2' in content
    assert 'bin/paniterm.resources/huxerui/resources.bin' in content
    assert 'payload.require(required())' in content
    assert 'Paniterm.app' in content
    assert 'paniterm.exe' in content


@pytest.mark.isolation
@pytest.mark.parametrize("check", [
    assert_no_exec_xvm,
    assert_no_bashrc_modification,
    assert_no_direct_path_modification,
    assert_no_direct_pkg_manager,
    assert_uses_new_api,
])
def test_isolation(check):
    check(PKG_FILE)


@pytest.mark.index
def test_registration():
    assert_xim_add_succeeds(PKG_FILE)
