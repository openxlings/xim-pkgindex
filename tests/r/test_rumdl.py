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

PKG_FILE = "pkgs/r/rumdl.lua"


@pytest.mark.static
def test_portable_release():
    meta = parse_xpkg(PKG_FILE)
    assert_required_fields(meta)
    assert_valid_spec(meta)
    assert_valid_type(meta)
    assert meta.name == "rumdl"
    assert meta.namespace == "rvben"
    assert meta.has_xvm_enable
    assert set(meta.platforms) == {'macosx', 'linux'}
    content = meta.raw_content
    assert content.count('["latest"] = { ref = "0.4.2" }') == 2
    assert 'x86_64-unknown-linux-musl' in content
    assert 'aarch64-unknown-linux-musl' in content
    assert 'x86_64-apple-darwin' in content
    assert 'aarch64-apple-darwin' in content
    assert 'fs.is_file(path.join(dir, "LICENSE"))' in content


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
