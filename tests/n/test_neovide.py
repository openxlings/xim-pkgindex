"""Validate Neovide's verified Linux release and isolated xvm hooks."""

from pathlib import Path

import pytest

from tests.lib.assertions import (
    assert_config_registers_package_name,
    assert_no_bashrc_modification,
    assert_no_direct_path_modification,
    assert_no_direct_pkg_manager,
    assert_no_exec_xvm,
    assert_required_fields,
    assert_uses_new_api,
    assert_valid_spec,
    assert_valid_type,
    assert_valid_xvm_node_kinds,
)
from tests.lib.xpkg_parser import parse_xpkg


RECIPE = "pkgs/n/neovide.lua"
ROOT = Path(__file__).resolve().parents[2]


@pytest.mark.static
def test_metadata_and_verified_resource():
    meta = parse_xpkg(RECIPE)
    assert_required_fields(meta)
    assert_valid_spec(meta)
    assert_valid_type(meta)
    assert_valid_xvm_node_kinds(meta)
    assert_config_registers_package_name(meta)
    assert meta.spec == "2"
    assert meta.name == "neovide"
    assert meta.programs == ["neovide"]
    assert set(meta.platforms) == {"linux"}
    assert 'archs = { "x86_64" }' in meta.raw_content

    recipe = (ROOT / RECIPE).read_text()
    assert '"latest"] = { ref = "0.17.5" }' in recipe
    assert '"0.17.5"]' in recipe
    assert "f6a941d88979a84890a2b39a6877437b232ee80d2fccc51ae4f78f1c9cdc6c24" in recipe
    assert "neovide-linux-x86_64.tar.gz" in recipe
    assert "xim:glibc@>=2.35" in recipe
    assert '"xim:graphics"' in recipe
    assert '"xim:fontconfig"' in recipe
    assert 'shell.exec({ "tar", "-xzf", archive, "-C", dir })' in recipe
    assert 'if not os.isfile(dir .. "/neovide") then' in recipe


@pytest.mark.isolation
def test_hooks_stay_in_subos():
    assert_no_bashrc_modification(RECIPE)
    assert_no_direct_path_modification(RECIPE)
    assert_no_direct_pkg_manager(RECIPE)
    assert_no_exec_xvm(RECIPE)
    assert_uses_new_api(RECIPE)
