"""Rivulo's portable archives keep the executable and engine together."""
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

PKG_FILE = "pkgs/r/rivulo.lua"


@pytest.mark.static
def test_portable_release():
    meta = parse_xpkg(PKG_FILE)
    assert_required_fields(meta)
    assert_valid_spec(meta)
    assert_valid_type(meta)
    assert meta.name == "rivulo"
    assert meta.namespace == "farnaherry"
    assert meta.has_xvm_enable
    assert set(meta.platforms) == {"linux", "macosx", "windows"}
    content = meta.raw_content
    for archive in ("linux-x86_64.tar.gz", "macos-arm64.zip", "windows-x86_64.zip"):
        assert f"v0.1.4/Rivulo-0.1.4-{archive}" in content
    assert "Rivulo.app/Contents/MacOS" in content
    assert "engines/aria2-next" in content
    assert "THIRD-PARTY-NOTICES.md" in content
    assert "payload.present(files())" in content
    assert "payload.require(files())" in content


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
