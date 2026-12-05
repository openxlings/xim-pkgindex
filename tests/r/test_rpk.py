"""Tests for the Redpanda rpk CLI package (not the Redpanda server)."""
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
    assert_no_typos,
    assert_required_fields,
    assert_uses_new_api,
    assert_valid_spec,
    assert_valid_type,
    assert_xim_add_succeeds,
)
from tests.lib.xpkg_parser import parse_xpkg

PKG = "rpk"
PKG_FILE = "pkgs/r/rpk.lua"
VERSION = "26.2.2"
ROOT = Path(__file__).resolve().parents[2]


def _run_lua(script, *args):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter is unavailable")
    return subprocess.run(
        [lua, "-", *args], input=script, text=True, capture_output=True,
        check=True, cwd=ROOT,
    ).stdout


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_required_package_metadata(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_config_registers_package_name(meta)
        assert_no_typos(PKG_FILE)
        assert meta.name == PKG
        assert meta.spec == "2"
        assert meta.programs == ["rpk"]

    @pytest.mark.static
    def test_release_assets_and_sha256(self):
        _run_lua(r'''
import = function() end
dofile(arg[1])
assert(package.repo == "https://github.com/redpanda-data/redpanda")
assert(package.programs[1] == "rpk" and #package.programs == 1)
assert(package.xvm_enable == true)
local expected = {
    linux = {
        os = "linux",
        hashes = {
            x86_64 = "e4d5fa4b4a3ce8f773226ab8e87de1f71394a702aa955e2b2093012fe13f761e",
            aarch64 = "111be6e5005d106cb760615d0fa8df0d5963303ac13195daca52cce7c711fcf1",
        },
    },
    macosx = {
        os = "darwin",
        hashes = {
            x86_64 = "530c9a2ae8f99269c92785a9133919b5a5e83f96fa8f47cb5e742f53e8b1d6df",
            aarch64 = "c9313e2ede62c95d05c6a627eaa6d0d89b12e819c5e487025de0275170620f14",
        },
    },
    windows = {
        os = "windows",
        hashes = {
            x86_64 = "50db4983d1ff9586870c976f3b64aa0c4f2bc58e6ff1b6666756f99092e22f99",
            aarch64 = "8618bde935942e1424138d2b1af02d21d4c23fb73162f66e1f1f393d63ee1d9d",
        },
    },
}
local count = 0
for platform, spec in pairs(expected) do
    local entry = assert(package.xpm[platform])
    assert(entry.latest.ref == "''' + VERSION + r'''")
    local version = assert(entry[entry.latest.ref])
    assert(entry.source == "https://github.com/redpanda-data/redpanda/releases/download/v${version}/rpk-"
        .. spec.os .. "-${arch_alias}.zip")
    assert(version.arch_alias.x86_64 == "amd64" and version.arch_alias.aarch64 == "arm64")
    for arch, expected_hash in pairs(spec.hashes) do
        assert(version.sha256[arch] == expected_hash, platform .. "/" .. arch .. " checksum mismatch")
        assert(#expected_hash == 64 and expected_hash:match("^[0-9a-f]+$"))
        count = count + 1
    end
    for arch in pairs(version.sha256) do
        assert(spec.hashes[arch], "unexpected architecture " .. platform .. "/" .. arch)
    end
end
assert(count == 6)
''', PKG_FILE)

    @pytest.mark.static
    def test_install_config_uninstall_actions(self):
        _run_lua(r'''
import = function() end
dofile(arg[1])
local files, execs, added, removed = {}, {}, {}, {}
pkginfo = {
    install_file = function() return "/cache/rpk-linux-amd64.zip" end,
    install_dir = function() return "/xpkgs/rpk/26.2.2" end,
}
os.isfile = function(path) return files[path] == true end
os.tryrm = function(path) files[path] = nil end
fs = { mkdir_p = function() end }
os.mv = function(source, target)
    assert(files[source], "staged rpk executable missing")
    files[source] = nil
    files[target] = true
end
system = { exec = function(command) execs[#execs + 1] = command end }
payload = { require = function(names)
    assert(#names == 1 and names[1] == "rpk")
    assert(files["/xpkgs/rpk/26.2.2/rpk"], "rpk not installed in package directory")
end }
xvm = {
    add = function(name, options) added[#added + 1] = {name, options} end,
    remove = function(name) removed[#removed + 1] = name end,
}
files["/cache/rpk"] = true
assert(install() == true)
assert(not files["/cache/rpk"])
assert(files["/xpkgs/rpk/26.2.2/rpk"])
assert(#execs == 1 and execs[1]:find("chmod +x", 1, true))
assert(config() == true)
assert(#added == 1 and added[1][1] == "rpk")
assert(added[1][2].bindir == "/xpkgs/rpk/26.2.2")
assert(uninstall() == true)
assert(#removed == 1 and removed[1] == "rpk")

-- Windows uses the shared zip extractor and registers the .exe in the same bindir.
files, execs, added, removed = {}, {}, {}, {}
pkginfo.install_file = function() return "C:/cache/rpk-windows-amd64.zip" end
pkginfo.install_dir = function() return "C:/xpkgs/rpk/26.2.2" end
payload.unpack = function(options)
    assert(type(options) == "table" and next(options) == nil)
    files["C:/xpkgs/rpk/26.2.2/rpk.exe"] = true
end
payload.require = function(names)
    assert(#names == 1 and names[1] == "rpk.exe")
    assert(files["C:/xpkgs/rpk/26.2.2/rpk.exe"])
end
assert(install() == true)
assert(#execs == 0, "Windows must not run POSIX chmod")
assert(config() == true and added[1][2].bindir == "C:/xpkgs/rpk/26.2.2")
assert(uninstall() == true and removed[1] == "rpk")
''', PKG_FILE)


class TestIsolation:
    @pytest.mark.isolation
    def test_no_host_configuration(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        source = Path(PKG_FILE).read_text(encoding="utf-8")
        imports = set(re.findall(r'import\("([^\"]+)"\)', source))
        assert imports == {
            "xim.libxpkg.fs",
            "xim.libxpkg.pkginfo",
            "xim.libxpkg.system",
            "xim.libxpkg.xvm",
            "xim.pkgindex.payload",
        }
        assert not re.search(r'\b(?:path\.|is_host\(|os\.host\(|raise\()', source)
        assert "os.setenv" not in source and "os.addenv" not in source


class TestIndex:
    @pytest.mark.index
    def test_xim_add(self):
        assert_xim_add_succeeds(PKG_FILE)
