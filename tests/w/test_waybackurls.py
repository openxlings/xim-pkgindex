"""Tests for the waybackurls package."""
import os
from pathlib import Path
import re
import shutil
import subprocess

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
    assert_xim_add_succeeds,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "waybackurls"
PKG_FILE = "pkgs/w/waybackurls.lua"
VERSION = "0.1.0"
REPO_ROOT = Path(__file__).resolve().parents[2]


def _shim():
    suffix = ".exe" if os.name == "nt" else ""
    subos = os.environ.get("XLINGS_TEST_SUBOS", "default")
    shim = Path(xlings_home()) / "subos" / subos / "bin" / (PKG + suffix)
    assert shim.is_file(), f"waybackurls shim missing: {shim}"
    return shim


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_metadata(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert meta.spec == "2"
        assert_valid_type(meta)
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)

    @pytest.mark.static
    def test_release_matrix_and_update_urls(self):
        lua = shutil.which("lua5.4") or shutil.which("lua")
        assert lua, "Lua is required to evaluate the resource matrix"
        source = r'''
function import() end
assert(loadfile(arg[1]))()
local releases = {
    linux = {
        asset = "waybackurls-linux-amd64-0.1.0.tgz",
        sha256 = "884786132d11c8eb838fc88626dad96494207c79e436a72870a7d69f147500a6",
    },
    macosx = {
        asset = "waybackurls-darwin-amd64-0.1.0.tgz",
        sha256 = "0ae11ae616ed497826be91604ed2e977299d8dd78431a1ebc42c5d9cfe438c6c",
    },
    windows = {
        asset = "waybackurls-windows-amd64-0.1.0.zip",
        sha256 = "1b0d51d9d73c08b863fd15ef770524330bdf18ebbf5fb2c3a9d8e21c301e6729",
    },
}
assert(package.archs[1] == "x86_64" and #package.archs == 1)
assert(package.programs[1] == "waybackurls" and package.xvm_enable)
local auto = assert(package.extensions.autoupdate)
assert(auto.source == package.repo .. "/releases")
assert(auto.resources.GLOBAL.required == true and auto.resources.CN == nil)
for platform, release in pairs(releases) do
    local p = assert(package.xpm[platform])
    assert(p.latest.ref == "0.1.0")
    local entry = assert(p["0.1.0"])
    assert(entry.sha256.x86_64 == release.sha256)
    assert(entry.sha256.aarch64 == nil)
    local resolved = p.source:gsub("%${version}", "0.1.0")
    local update = auto.resources.GLOBAL.url[platform].x86_64
        :gsub("%${tag}", "v0.1.0"):gsub("%${version}", "0.1.0")
    local expected = "https://github.com/tomnomnom/waybackurls/releases/download/v0.1.0/" .. release.asset
    assert(resolved == expected, platform .. " xpm URL mismatch")
    assert(update == expected, platform .. " updater URL mismatch")
end
'''
        subprocess.run(
            [lua, "-", PKG_FILE], input=source, text=True, check=True,
            cwd=REPO_ROOT, capture_output=True, timeout=15,
        )

    @pytest.mark.static
    def test_imports_and_hooks_stay_within_xpkg_api(self, meta):
        assert set(meta.imports) == {
            "xim.libxpkg.pkginfo", "xim.libxpkg.system", "xim.libxpkg.xvm",
            "xim.pkgindex.payload",
        }
        assert_uses_new_api(PKG_FILE)
        assert not re.search(r"\b(?:path\.|is_host\(|os\.(?:host|arch|curdir|execv)\(|raise\()",
                             meta.raw_content)


class TestIsolation:
    @pytest.mark.isolation
    def test_no_direct_xvm_execution(self):
        assert_no_exec_xvm(PKG_FILE)

    @pytest.mark.isolation
    def test_no_host_environment_mutation(self):
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)


class TestIndex:
    @pytest.mark.index
    def test_xim_add(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        from tests.lib.assertions import assert_install_succeeds
        assert_install_succeeds(under_test(PKG))


class TestVerify:
    @pytest.mark.verify
    def test_help_lists_archive_lookup_options(self):
        result = subprocess.run([str(_shim()), "-h"], capture_output=True,
                                text=True, timeout=15)
        assert result.returncode == 0
        output = result.stdout + result.stderr
        assert "Usage of" in output
        assert "-get-versions" in output
        assert "-no-subs" in output
        assert "-dates" in output

    @pytest.mark.verify
    def test_installed_executable_exists(self):
        version_roots = list(
            (Path(xlings_home()) / "data" / "xpkgs").glob(
                f"*-x-{PKG}/{VERSION}"
            )
        )
        exe = "waybackurls.exe" if os.name == "nt" else "waybackurls"
        assert any((root / exe).is_file() for root in version_roots), (
            f"installed {exe} missing from package roots: {version_roots}"
        )
