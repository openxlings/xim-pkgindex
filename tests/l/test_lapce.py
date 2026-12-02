"""Static and isolation coverage for Lapce's verified Linux release archives."""
import re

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

PKG_FILE = "pkgs/l/lapce.lua"
VERSION = "0.4.6"
EXPECTED = {
    "x86_64": (
        "amd64",
        "7a0945e6862bbe207316ba05ac5d634fc8a55069b61e4ec8989af632250d0984",
    ),
    "aarch64": (
        "arm64",
        "7a249eb41bc9f8ddbd94abb51ccdc1d233e33927e6eb9c63e103ea1d9c1530ec",
    ),
}


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


def hook(source, name):
    match = re.search(rf"^function {name}\(\)\n(.*?)^end$", source, re.M | re.S)
    assert match, f"Missing {name} hook"
    return match.group(1)


class TestStatic:
    @pytest.mark.static
    def test_metadata_and_exact_release_resources(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert meta.spec == "2"
        assert_valid_type(meta)
        assert_valid_xvm_node_kinds(meta)
        assert_config_registers_package_name(meta)
        assert meta.programs == ["lapce"]
        assert meta.platforms == {"linux": True}
        assert "autoupdate" not in meta.raw_content
        assert "https://github.com/lapce/lapce/releases/download/v${version}/lapce-linux-${arch_alias}.tar.gz" in meta.raw_content
        for arch, (alias, digest) in EXPECTED.items():
            assert re.search(rf'{arch}\s*=\s*"{alias}"', meta.raw_content)
            assert digest in meta.raw_content and len(digest) == 64
        assert '"latest"] = { ref = "0.4.6" }' in meta.raw_content

    @pytest.mark.static
    def test_archive_layout_and_xvm_hooks(self, meta):
        source = meta.raw_content
        install = hook(source, "install")
        config = hook(source, "config")
        uninstall = hook(source, "uninstall")
        installed = hook(source, "installed")
        assert 'archive:match("^(.*)/[^/]+$") .. "/Lapce"' in install
        assert 'os.mv(source, dir)' in install
        assert 'assert(os.isfile(dir .. "/lapce")' in install
        assert 'os.isfile(pkginfo.install_dir() .. "/lapce")' in installed
        assert 'xvm.add("lapce", { bindir = pkginfo.install_dir() })' in config
        assert 'xvm.remove("lapce")' in uninstall


class TestIsolation:
    @pytest.mark.isolation
    def test_hooks_use_supported_xpkg_apis_and_do_not_change_host(self, meta):
        assert_uses_new_api(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_exec_xvm(PKG_FILE)
        hooks = "\n".join(hook(meta.raw_content, name) for name in ("install", "config", "uninstall", "installed"))
        assert not re.search(r"\b(?:path\.|os\.host\(|is_host\(|raise\()", hooks)
