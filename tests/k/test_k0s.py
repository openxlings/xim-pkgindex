"""Tests for the k0s package."""
import os
from pathlib import Path
import shutil
import subprocess

import pytest

from tests.lib.xpkg_parser import parse_xpkg
from tests.lib.assertions import (
    assert_config_registers_package_name,
    assert_install_succeeds,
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
    assert_xvm_registered,
)
from tests.lib.platform_utils import skip_if_not, xlings_home

PKG = "k0s"
PKG_FILE = "pkgs/k/k0s.lua"
RELEASE_VERSION = "v1.37.2+k0s.1"
REPO_ROOT = Path(__file__).resolve().parents[2]


def _k0s_bin() -> str:
    subos = os.environ.get("XLINGS_TEST_SUBOS")
    candidates = [subos] if subos else ["current", "default"]
    for name in candidates:
        candidate = Path(xlings_home()) / "subos" / name / "bin" / "k0s"
        if candidate.is_file():
            return str(candidate)
    found = shutil.which("k0s")
    assert found, "k0s binary not found in subos bin or PATH"
    return found


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_required_fields(self, meta):
        assert_required_fields(meta)

    @pytest.mark.static
    def test_valid_spec(self, meta):
        assert_valid_spec(meta)
        assert meta.spec == "2"

    @pytest.mark.static
    def test_valid_type(self, meta):
        assert_valid_type(meta)

    @pytest.mark.static
    def test_no_typos(self):
        assert_no_typos(PKG_FILE)

    @pytest.mark.static
    def test_config_registers_package_name(self, meta):
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)

    @pytest.mark.static
    def test_supported_platform_and_release_matrix(self, meta):
        assert meta.programs == ["k0s"]
        assert_platform_supported(meta, "linux")
        assert set(meta.platforms) == {"linux"}

    @pytest.mark.static
    def test_latest_resource_checksums_and_autoupdate(self):
        lua = shutil.which("lua5.4") or shutil.which("lua")
        if not lua:
            pytest.skip("Lua interpreter is unavailable")
        script = r'''
function import() end
dofile("pkgs/k/k0s.lua")
local p = package
assert(p.extensions.autoupdate.source == "https://github.com/k0sproject/k0s/releases")
local xpm = p.xpm.linux
assert(xpm.latest.ref == "1.37.2+k0s.1")
local v = xpm["1.37.2+k0s.1"]
assert(v.x86_64.url:find("v1.37.2%2Bk0s.1", 1, true))
assert(v.aarch64.url:find("v1.37.2%2Bk0s.1", 1, true))
assert(v.x86_64.url:match("%-amd64$") and v.aarch64.url:match("%-arm64$"))
assert(v.x86_64.sha256 == "4770cf89ff45e43292819f6e3a02a25a453bc750c777f6f7ad2de335f3f41df5")
assert(v.aarch64.sha256 == "d04426041ef9ac002b957fbf43fc36dd736398147db7589fad53687753bedd52")
assert(not v.x86_64.sha256:find("[^0-9a-f]") and #v.x86_64.sha256 == 64)
assert(not v.aarch64.sha256:find("[^0-9a-f]") and #v.aarch64.sha256 == 64)
local urls = p.extensions.autoupdate.resources.GLOBAL.url.linux
assert(urls.x86_64:match("%-amd64$") and urls.aarch64:match("%-arm64$"))
'''
        subprocess.run([lua, "-"], input=script, text=True, capture_output=True,
                       check=True, cwd=REPO_ROOT)

class TestIsolation:
    @pytest.mark.isolation
    def test_uses_new_api(self):
        assert_uses_new_api(PKG_FILE)

    @pytest.mark.isolation
    def test_no_exec_xvm(self):
        assert_no_exec_xvm(PKG_FILE)

    @pytest.mark.isolation
    def test_no_direct_pkg_manager(self):
        assert_no_direct_pkg_manager(PKG_FILE)

    @pytest.mark.isolation
    def test_no_bashrc_modification(self):
        assert_no_bashrc_modification(PKG_FILE)

    @pytest.mark.isolation
    def test_no_direct_path_modification(self):
        assert_no_direct_path_modification(PKG_FILE)


class TestIndex:
    @pytest.mark.index
    def test_xim_add(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @skip_if_not("linux")
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(PKG)


class TestVerify:
    @skip_if_not("linux")
    @pytest.mark.verify
    def test_xvm_registered(self):
        assert_xvm_registered(PKG)

    @skip_if_not("linux")
    @pytest.mark.verify
    def test_k0s_version(self):
        result = subprocess.run(
            [_k0s_bin(), "version"], text=True, capture_output=True,
            check=True, timeout=15,
        )
        assert RELEASE_VERSION in result.stdout

    @skip_if_not("linux")
    @pytest.mark.verify
    def test_k0s_help(self):
        result = subprocess.run(
            [_k0s_bin(), "--help"], text=True, capture_output=True,
            check=True, timeout=15,
        )
        assert "k0s" in result.stdout.lower()
