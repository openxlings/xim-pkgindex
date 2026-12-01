"""Feroxbuster official binary resources and offline CLI verification."""
from pathlib import Path
import os
import re
import shutil
import subprocess

import pytest

from tests.lib.xpkg_parser import parse_xpkg
from tests.lib.assertions import (
    assert_required_fields, assert_valid_spec, assert_valid_type,
    assert_no_typos, assert_valid_xvm_node_kinds,
    assert_config_registers_package_name,
    assert_no_exec_xvm, assert_no_bashrc_modification,
    assert_no_direct_path_modification, assert_uses_new_api,
    assert_no_direct_pkg_manager, assert_xim_add_succeeds,
    assert_install_succeeds, assert_xvm_registered,
)
from tests.lib.platform_utils import under_test, xlings_home

PKG = "feroxbuster"
PKG_FILE = "pkgs/f/feroxbuster.lua"
VERSION = "2.14.0"


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_metadata(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_valid_xvm_node_kinds(meta)
        assert_config_registers_package_name(meta)
        assert_no_typos(PKG_FILE)
        assert meta.spec == "2"
        assert meta.programs == [PKG]

    @pytest.mark.static
    def test_official_resource_matrix(self):
        lua = shutil.which("lua5.4") or shutil.which("lua")
        if not lua:
            pytest.skip("Lua interpreter is unavailable")
        subprocess.run([lua, "-", PKG_FILE], input=r'''
import = function() end
dofile(arg[1])
local expected = {
    linux = {
        x86_64 = {"x86_64-linux-feroxbuster.tar.gz", "3ab2cefdb03af090bcf11c4b82bd85a7e8a2b4439237ac06993568eade28ee96"},
        aarch64 = {"aarch64-linux-feroxbuster.zip", "8b3c30a2baf249963331ac1f9417e44eeadc00774b127e2452786a4f32a9a7ea"},
    },
    macosx = {
        x86_64 = {"x86_64-macos-feroxbuster.tar.gz", "4db372eb890351cee78ea10b2c14f6af2cb449dffe6ced12d98a10bfd8c74694"},
        aarch64 = {"aarch64-macos-feroxbuster.tar.gz", "17b10c356f724000741cf328101ad107fd8d0224c3db9828ad8986947c669717"},
    },
    windows = {
        x86_64 = {"x86_64-windows-feroxbuster.exe.zip", "a0619feef7de06e25bde4c67ae85227c16afb4d4df43bb57230205219536120a"},
    },
}
assert(#package.archs == 2 and package.archs[1] == "x86_64" and package.archs[2] == "aarch64")
for platform, arches in pairs(expected) do
    local p = assert(package.xpm[platform])
    assert(p.latest.ref == "2.14.0")
    local entry = assert(p[p.latest.ref])
    for arch, resource in pairs(arches) do
        local url, hash
        if entry[arch] then
            url, hash = entry[arch].url, entry[arch].sha256
        else
            url = p.source:gsub("${version}", p.latest.ref):gsub("${arch}", arch)
            hash = entry.sha256[arch]
        end
        assert(url == "https://github.com/epi052/feroxbuster/releases/download/v2.14.0/" .. resource[1])
        assert(hash == resource[2], platform .. "/" .. arch .. " digest mismatch")
    end
end
local win = package.xpm.windows
assert(win["2.14.0"].aarch64 == nil and win["2.14.0"].sha256.aarch64 == nil)
assert(win.deps.runtime[1] == "xim:vcruntime" and #win.deps.runtime == 1)
''', text=True, capture_output=True, check=True)


class TestIsolation:
    @pytest.mark.isolation
    @pytest.mark.parametrize("check", [
        assert_no_exec_xvm, assert_no_bashrc_modification,
        assert_no_direct_path_modification, assert_uses_new_api,
        assert_no_direct_pkg_manager,
    ])
    def test_policy(self, check):
        check(PKG_FILE)

    @pytest.mark.isolation
    def test_portable_api_boundary(self):
        src = Path(PKG_FILE).read_text(encoding="utf-8")
        assert set(re.findall(r'import\("([^"]+)"\)', src)) <= {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.xvm",
            "xim.pkgindex.payload", "xim.pkgindex.shell",
        }
        assert not re.search(r'\b(?:path\.|is_host\(|os\.host\(|raise\()', src)


class TestIndex:
    @pytest.mark.index
    def test_registration(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test(PKG, VERSION))


class TestVerify:
    @pytest.mark.verify
    def test_registration(self):
        assert_xvm_registered(PKG)

    @pytest.mark.verify
    @pytest.mark.parametrize("option, expected", [
        ("--version", "feroxbuster 2.14.0"),
        ("--help", "--wordlist"),
    ])
    def test_offline_cli(self, option, expected):
        subos = os.environ.get("XLINGS_TEST_SUBOS", "current")
        suffix = ".exe" if os.name == "nt" else ""
        shim = Path(xlings_home()) / "subos" / subos / "bin" / (PKG + suffix)
        result = subprocess.run([shim, option], capture_output=True, text=True,
                                timeout=15, check=True)
        assert expected in result.stdout + result.stderr
