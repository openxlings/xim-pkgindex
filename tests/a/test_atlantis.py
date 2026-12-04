"""Tests for the Atlantis package."""
import os
from pathlib import Path
import shutil
import subprocess

import pytest

from tests.lib.xpkg_parser import parse_xpkg
from tests.lib.assertions import (
    assert_required_fields,
    assert_valid_spec,
    assert_valid_type,
    assert_no_exec_xvm,
    assert_no_bashrc_modification,
    assert_no_direct_path_modification,
    assert_uses_new_api,
    assert_no_direct_pkg_manager,
    assert_xim_add_succeeds,
    assert_install_succeeds,
    assert_command_output,
    assert_xvm_registered,
    assert_xvm_shim_exists,
)
from tests.lib.platform_utils import skip_if_not, under_test

PKG = "atlantis"
PKG_FILE = "pkgs/a/atlantis.lua"
REPO = Path(__file__).resolve().parents[2]
VERSION = "0.50.0"
ASSETS = {
    "linux": {
        "x86_64": ("atlantis_linux_amd64.zip", "f07328d3be2c9704c566a8a02366427b4da3f57e0ef112daebf6829e6b636fe9"),
        "aarch64": ("atlantis_linux_arm64.zip", "457224711d024c4d36a7eb4e705b5be3a0a35b793b812b9bed7be9d67c53356a"),
    },
    "macosx": {
        "x86_64": ("atlantis_darwin_amd64.zip", "9632143d4494afdff7bce8fc5a39a793631f31ac8268480990856b44ba5244ab"),
        "aarch64": ("atlantis_darwin_arm64.zip", "41110c62ef84759dbd3accbc48e50ebf3f879bb7c90999139bc9f063aaa8fb5e"),
    },
    "windows": {
        "x86_64": ("atlantis_windows_amd64.zip", "fa164c4a6c56af37d3d08d6e8454534eeb899342b4f097809b875f1afd53e008"),
    },
}


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_required_metadata(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert meta.programs == [PKG]

    @pytest.mark.static
    def test_platform_assets_and_checksums(self):
        import re
        source = (REPO / PKG_FILE).read_text()
        assert 'source = "https://github.com/runatlantis/atlantis/releases"' in source
        for platform, arches in ASSETS.items():
            for arch, (asset, digest) in arches.items():
                assert asset in source
                assert digest in source
                assert re.fullmatch(r"[0-9a-f]{64}", digest)
        assert_no_direct_pkg_manager(PKG_FILE)



class TestIsolation:
    @pytest.mark.isolation
    def test_package_isolation(self):
        source = (REPO / PKG_FILE).read_text()
        assert "os.host(" not in source
        assert "os.setenv(\"PATH\"" not in source
        assert "os.addenv(\"PATH\"" not in source


class TestIndex:
    @pytest.mark.index
    def test_xim_add(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test(PKG))


class TestVerify:
    @pytest.mark.verify
    def test_atlantis_cli(self):
        skip_if_not("linux")
        assert_command_output("atlantis version", contains=VERSION)
        assert_command_output("atlantis server --help", contains="repo-config")
        assert_xvm_registered(PKG)
        assert_xvm_shim_exists(PKG)


    @pytest.mark.verify
    def test_invalid_repo_config_is_rejected_without_starting_server(self):
        skip_if_not("linux")
        cli = shutil.which("atlantis")
        assert cli
        result = subprocess.run(
            [cli, "server", "--gh-user", "test", "--gh-token", "test",
             "--repo-allowlist=github.com/acme/*", "--repo-config-json=not-json"],
            capture_output=True, text=True, timeout=15,
        )
        assert result.returncode != 0
        assert "parsing --repo-config-json" in result.stderr
