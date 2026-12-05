"""Tests for the vcluster CLI package."""
import re
from pathlib import Path

import pytest

from tests.lib.assertions import (
    assert_config_registers_package_name,
    assert_no_bashrc_modification,
    assert_no_direct_path_modification,
    assert_no_direct_pkg_manager,
    assert_no_exec_xvm,
    assert_no_typos,
    assert_platform_supported,
    assert_required_fields,
    assert_uses_new_api,
    assert_valid_spec,
    assert_valid_type,
    assert_valid_xvm_node_kinds,
    assert_xim_add_succeeds,
)
from tests.lib.xpkg_parser import parse_xpkg

PKG = "vcluster"
PKG_FILE = "pkgs/v/vcluster.lua"


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_required_fields(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert meta.spec == "2"
        assert_valid_type(meta)
        assert meta.name == PKG
        assert meta.programs == [PKG]
        assert meta.has_install and meta.has_installed and meta.has_config and meta.has_uninstall
        assert meta.has_xvm_enable

    @pytest.mark.static
    def test_supported_platforms(self, meta):
        assert set(meta.platforms) == {"linux", "macosx", "windows"}
        for platform in ("linux", "macosx", "windows"):
            assert_platform_supported(meta, platform)

    @pytest.mark.static
    def test_release_resources_and_hooks(self, meta):
        source = meta.raw_content
        expected_assets = (
            "vcluster-linux-amd64",
            "vcluster-linux-arm64",
            "vcluster-darwin-amd64",
            "vcluster-darwin-arm64",
            "vcluster-windows-amd64.exe",
        )
        for asset in expected_assets:
            assert asset in source
        assert source.count('ref = "0.38.0"') == 3
        assert source.count('"0.38.0"] = {') == 3
        checksums = re.findall(r'"([0-9a-f]{64})"', source)
        assert len(checksums) == 5
        assert len(set(checksums)) == 5
        assert not re.search(r"standalone|syncer|fips", source, re.IGNORECASE)
        assert "vcluster.exe" in source

    @pytest.mark.static
    def test_xvm_node_kinds(self, meta):
        assert_valid_xvm_node_kinds(meta)
        assert_config_registers_package_name(meta)

    @pytest.mark.static
    def test_no_typos(self):
        assert_no_typos(PKG_FILE)


class TestIndex:
    @pytest.mark.index
    def test_xim_add(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestIsolation:
    @pytest.mark.isolation
    def test_hooks_do_not_modify_host_environment(self, meta):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        assert set(meta.imports) <= {
            "xim.libxpkg.fs",
            "xim.libxpkg.pkginfo",
            "xim.libxpkg.xvm",
            "xim.pkgindex.shell",
        }
        assert not re.search(r"\b(?:path\.|is_host\(|os\.host\(|raise\()", meta.raw_content)
