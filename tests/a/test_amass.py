"""Amass package checks; functional verification is strictly offline."""
import os
from pathlib import Path
import re
import shutil
import subprocess

import pytest

from tests.lib.assertions import (
    assert_required_fields, assert_valid_spec, assert_valid_type, assert_no_typos,
    assert_valid_xvm_node_kinds, assert_no_exec_xvm, assert_no_bashrc_modification,
    assert_no_direct_path_modification, assert_uses_new_api,
    assert_no_direct_pkg_manager, assert_xim_add_succeeds, assert_install_succeeds,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "amass"
PKG_FILE = "pkgs/a/amass.lua"
VERSION = "5.1.3"


def _lua(script, *args):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter is unavailable")
    subprocess.run([lua, "-", *args], input=script, text=True,
                   capture_output=True, check=True, timeout=10)


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_metadata(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_no_typos(PKG_FILE)
        assert_valid_xvm_node_kinds(meta)
        assert meta.programs == [PKG]
        assert set(meta.platforms) == {"linux", "macosx", "windows"}

    @pytest.mark.static
    def test_official_resource_matrix(self):
        _lua('''
import = function() end
dofile(arg[1])
assert(package.spec == "2" and package.xvm_enable)
assert(package.ci.mirror)
local auto = package.extensions.autoupdate
assert(auto.source == "https://github.com/owasp-amass/amass/releases")
assert(auto.resources.CN == nil)
local expected = {
    linux = {
        x86_64 = "4c12b725e4ce4981ece93a5e1566bd7391be1f349468856a79d31a43012ae201",
        aarch64 = "02316f4e5703420cd86890c3c61f6d56ed10277d2bfea076d4e5cfd1a6b6099a",
    },
    macosx = {
        x86_64 = "8b477f51ebe4c526c53250a3481b478e66d1bc2f4003b7d86540b65148bae124",
        aarch64 = "dabf6b8a1de05769e7d6639a14a172065a4bf802dc56ae8081110ba63a16a456",
    },
    windows = {
        x86_64 = "1ddc3fd322ea52f0d3f4e59bf3535f8c53e68ccd79ab0566168a66d6c54bc602",
    },
}
for plat, arches in pairs(expected) do
    local section = package.xpm[plat]
    assert(section.latest.ref == "5.1.3")
    local version = section["5.1.3"]
    local urls = auto.resources.GLOBAL.url[plat]
    for arch, hash in pairs(arches) do
        local url
        if section.source then
            assert(version.sha256[arch] == hash)
            local alias = arch == "x86_64" and "amd64" or "arm64"
            assert(version.arch_alias[arch] == alias)
            url = section.source.GLOBAL:gsub("%${version}", "5.1.3"):gsub("%${arch_alias}", alias)
        else
            assert(version[arch].sha256 == hash)
            url = version[arch].url
        end
        assert(urls[arch]:gsub("%${tag}", "v5.1.3") == url)
    end
    for arch in pairs(urls) do assert(arches[arch], "unexpected updater architecture") end
end
assert(package.xpm.windows["5.1.3"].aarch64 == nil)
''', PKG_FILE)

    @pytest.mark.static
    @pytest.mark.parametrize("stem,ext", [
        ("amass_linux_amd64", ""), ("amass_linux_arm64", ""),
        ("amass_darwin_amd64", ""), ("amass_darwin_arm64", ""),
        ("amass_windows_amd64", ".exe"),
    ])
    def test_complete_payload_and_registration(self, stem, ext):
        _lua('''
import = function() end
payload = assert(loadfile("libs/payload.lua"))()
dofile(arg[1])
local stem, ext = arg[2], arg[3]
local root = "/packages/amass/5.1.3"
local files, extracted = {}, true
local names = { "amass" .. ext, "LICENSE", "README.md",
                "resources/config.yaml", "resources/datasources.yaml" }
pkginfo = {
    name = function() return "amass" end,
    install_file = function() return "/cache/" .. stem .. ".tar.gz" end,
    install_dir = function() return root end,
}
os.isfile = function(p) return files[p] == true end
os.isdir = function(p) return extracted and p == "/cache/" .. stem end
os.tryrm = function() end
os.mv = function(src, dst)
    assert(src == "/cache/" .. stem and dst == root)
    extracted = false
    for _, name in ipairs(names) do files[root .. "/" .. name] = true end
end
fs = { mkdir_p = function() end }
log = { info = function() end }
local added, removed = 0, 0
xvm = {
    add = function(name, opt)
        assert(name == "amass" and opt.bindir == root)
        added = added + 1
    end,
    remove = function(name) assert(name == "amass"); removed = removed + 1 end,
}
assert(not installed())
assert(install() and installed())
for _, name in ipairs(names) do
    files[root .. "/" .. name] = nil
    assert(not installed(), "accepted missing " .. name)
    local ok, message = pcall(payload.require, names)
    assert(not ok and message:find(name, 1, true))
    files[root .. "/" .. name] = true
end
assert(config() and added == 1)
assert(uninstall() and removed == 1)
''', PKG_FILE, stem, ext)


class TestIsolation:
    @pytest.mark.isolation
    def test_subos_boundaries(self):
        for check in (assert_no_exec_xvm, assert_no_bashrc_modification,
                      assert_no_direct_path_modification, assert_uses_new_api,
                      assert_no_direct_pkg_manager):
            check(PKG_FILE)
        src = Path(PKG_FILE).read_text(encoding="utf-8")
        assert set(re.findall(r'import\("([^"]+)"\)', src)) == {
            "xim.libxpkg.pkginfo", "xim.libxpkg.xvm", "xim.pkgindex.payload",
        }
        assert not re.search(r'\b(?:path\.|is_host\(|os\.host\(|os\.curdir\(|raise\()', src)


class TestIndex:
    @pytest.mark.index
    def test_register(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test(PKG, VERSION))


class TestVerify:
    @pytest.mark.verify
    def test_offline_version(self, tmp_path):
        suffix = ".exe" if os.name == "nt" else ""
        base = Path(xlings_home()) / "subos"
        candidates = [base / subos / "bin" / (PKG + suffix)
                      for subos in (os.environ.get("XLINGS_TEST_SUBOS", "current"), "default")]
        shim = next((p for p in candidates if p.is_file()), None)
        assert shim is not None, f"Missing Amass shim: {candidates}"
        env = dict(os.environ, HOME=str(tmp_path), USERPROFILE=str(tmp_path),
                   XDG_CONFIG_HOME=str(tmp_path / "config"),
                   XDG_CACHE_HOME=str(tmp_path / "cache"))
        result = subprocess.run([str(shim), "-version"], env=env,
                                capture_output=True, text=True, timeout=10)
        assert result.returncode == 0, result.stdout + result.stderr
        assert os.environ.get("XLINGS_TEST_VERSION", VERSION) in result.stdout + result.stderr
