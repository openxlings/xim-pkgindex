"""Static and isolation checks for the Alacritty xpkg."""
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
    assert_required_fields,
    assert_uses_new_api,
    assert_valid_spec,
    assert_valid_type,
    assert_valid_xvm_node_kinds,
)
from tests.lib.xpkg_parser import parse_xpkg

PKG = "alacritty"
PKG_FILE = "pkgs/a/alacritty.lua"
VERSION = "0.17.0"
REPO = Path(__file__).resolve().parents[2]


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_metadata_and_resource_matrix(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert meta.spec == "2"
        assert_valid_type(meta)
        assert_valid_xvm_node_kinds(meta)
        assert meta.name == PKG
        assert meta.programs == [PKG]
        assert 'archs = {"x86_64"}' in meta.raw_content
        assert set(meta.platforms) == {"windows"}
        assert meta.has_installed and meta.has_install
        assert meta.has_config and meta.has_uninstall
        assert_config_registers_package_name(meta)

        content = (REPO / PKG_FILE).read_text(encoding="utf-8")
        assert 'source = "https://github.com/alacritty/alacritty/releases/download/v${version}/Alacritty-v${version}-portable.exe"' in content
        assert '"latest"] = { ref = "0.17.0" }' in content
        assert 'x86_64 = "5ad70ddc5c2a2bfe84084a2c4c73558e9360914f035a902d7a69277be7249f1f"' in content
        assert 'runtime = {"xim:vcruntime"}' in content
        assert 'alias = "Alacritty.exe"' in content

    @pytest.mark.static
    def test_executable_and_runtime_are_installed_app_locally(self):
        content = (REPO / PKG_FILE).read_text(encoding="utf-8")
        assert 'os.mv(source, dir .. "/Alacritty.exe")' in content
        assert 'pkginfo.dep_install_dir("xim:vcruntime")' in content
        assert 'os.cp(dll, dir)' in content
        assert 'os.isfile(dir .. "/Alacritty.exe")' in content
        assert_no_typos(PKG_FILE)


class TestIsolation:
    @pytest.mark.isolation
    def test_hooks_use_only_libxpkg_imports(self):
        content = (REPO / PKG_FILE).read_text(encoding="utf-8")
        imports = set(re.findall(r'import\("([^"]+)"\)', content))
        assert imports == {"xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.xvm"}
        assert not re.search(r"\b(?:path\.|is_host\(|os\.host\(|raise\()", content)
        assert_uses_new_api(PKG_FILE)

    @pytest.mark.isolation
    def test_no_host_configuration_or_package_manager_changes(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)

    @pytest.mark.isolation
    def test_runtime_dependency_and_xvm_registration(self, meta):
        content = (REPO / PKG_FILE).read_text(encoding="utf-8")
        assert 'deps = { runtime = {"xim:vcruntime"} }' in content
        assert 'xvm.add("alacritty", { bindir = pkginfo.install_dir(), alias = "Alacritty.exe" })' in content
        assert 'xvm.remove("alacritty")' in content
        assert meta.has_xvm_enable
