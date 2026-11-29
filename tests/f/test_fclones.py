"""Tests for the official, isolated fclones binaries."""
from pathlib import Path
import re
import shutil
import subprocess

import pytest

from tests.lib.xpkg_parser import parse_xpkg
from tests.lib.assertions import (
    assert_required_fields, assert_valid_spec, assert_valid_type, assert_no_typos,
    assert_config_registers_package_name, assert_valid_xvm_node_kinds,
    assert_no_exec_xvm, assert_no_bashrc_modification,
    assert_no_direct_path_modification, assert_uses_new_api,
    assert_no_direct_pkg_manager, assert_xim_add_succeeds, assert_install_succeeds,
    assert_xvm_registered,
)
from tests.lib.platform_utils import current_platform, under_test

PKG = "fclones"
PKG_FILE = "pkgs/f/fclones.lua"
REPO = Path(__file__).resolve().parents[2]
VERSION = "0.35.0"


def _run_lua(script):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua is required for recipe contract checks")
    subprocess.run(
        [lua, "-", PKG_FILE], input=script, text=True,
        capture_output=True, check=True, cwd=REPO, timeout=10,
    )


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
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)
        assert meta.spec == "2"
        assert meta.programs == [PKG]
        assert set(meta.platforms) == {"linux", "windows"}
        assert meta.has_install and meta.has_config and meta.has_uninstall
        assert meta.has_installed and meta.has_xvm_enable

    @pytest.mark.static
    def test_verified_resources_and_autoupdate(self):
        _run_lua('''
import = function() end
dofile(arg[1])
assert(#package.archs == 1 and package.archs[1] == "x86_64")
local auto = package.extensions.autoupdate
assert(auto.source == "https://github.com/pkolaczk/fclones/releases")
assert(auto.resources.CN == nil)
local expected = {
    linux = {
        "https://github.com/pkolaczk/fclones/releases/download/v0.35.0/fclones-0.35.0-linux-musl-x86_64.tar.gz",
        "9eae0466e5b78871cf25822e503ee9efbfa28dc36cc167060c4a4920306389ac",
    },
    windows = {
        "https://github.com/pkolaczk/fclones/releases/download/v0.35.0/fclones-0.35.0-windows-x86_64.zip",
        "cbbc14167d93d3c550af5e38b617437b9c89b8eb3a5aaf8903a9ea6e5b551424",
    },
}
local count = 0
for plat, entry in pairs(package.xpm) do
    count = count + 1
    local want = assert(expected[plat])
    assert(entry.latest.ref == "0.35.0")
    assert(entry.deps == nil)
    assert(entry["0.35.0"].sha256.x86_64 == want[2])
    assert(entry["0.35.0"].sha256.aarch64 == nil)
    local url = entry.source:gsub("%${version}", "0.35.0"):gsub("%${arch}", "x86_64")
    assert(url == want[1])
    local candidate = auto.resources.GLOBAL.url[plat].x86_64
    candidate = candidate:gsub("%${tag}", "v0.35.0"):gsub("%${version}", "0.35.0")
    assert(candidate == url)
end
assert(count == 2)
''')

    @pytest.mark.static
    def test_hooks_and_missing_payload(self):
        _run_lua('''
import = function() end
winpath = assert(loadfile("libs/winpath.lua"))()
payload = assert(loadfile("libs/payload.lua"))()
shell = assert(loadfile("libs/shell.lua"))()
dofile(arg[1])
local host, archive, dir
local files, execs, adds, removes
local produce = true
os.host = function() return host end
os.getenv = function(key)
    if key == "OS" and host == "windows" then return "Windows_NT" end
    if key == "SystemRoot" then return "C:\\\\Windows" end
end
os.isdir = function() return false end
os.isfile = function(p) return files[p] == true end
os.tryrm = function() files = {} end
fs = { mkdir_p = function() end }
log = { info = function() end }
pkginfo = {
    name = function() return "fclones" end,
    install_dir = function() return dir end,
    install_file = function() return archive end,
}
system = { exec = function(cmd)
    execs[#execs + 1] = cmd
    if produce then
        files[dir .. (host == "windows" and "/fclones.exe" or "/fclones")] = true
    end
end }
xvm = {
    add = function(name, options) adds[#adds + 1] = {name, options} end,
    remove = function(name) removes[#removes + 1] = name end,
}
for _, platform in ipairs({"linux", "windows"}) do
    host = platform
    dir = host == "windows" and "C:/xpkgs/fclones/0.35.0" or "/xpkgs/fclones/0.35.0"
    archive = host == "windows" and "C:/cache/fclones.zip" or "/cache/fclones.tar.gz"
    files, execs, adds, removes = {}, {}, {}, {}
    assert(not installed())
    assert(install())
    assert(installed())
    if host == "linux" then
        assert(#execs == 2)
        assert(execs[1] == "'tar' '-xzf' '/cache/fclones.tar.gz' '--strip-components=3' '-C' '/xpkgs/fclones/0.35.0'")
        assert(execs[2] == "'chmod' '+x' '/xpkgs/fclones/0.35.0/fclones'")
    else
        assert(#execs == 1)
        assert(execs[1] == 'C:\\\\Windows\\\\System32\\\\tar.exe -xf "C:\\\\cache\\\\fclones.zip" -C "C:\\\\xpkgs\\\\fclones\\\\0.35.0"')
    end
    assert(config())
    assert(#adds == 1 and adds[1][1] == "fclones" and adds[1][2].bindir == dir)
    assert(uninstall())
    assert(#removes == 1 and removes[1] == "fclones")
    produce = false
    local ok, message = pcall(install)
    assert(not ok and message:find("files missing", 1, true))
    assert(not installed())
    produce = true
end
''')


class TestIsolation:
    @pytest.mark.isolation
    def test_subos_compliance(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)

    @pytest.mark.isolation
    def test_portable_api_boundary(self):
        src = (REPO / PKG_FILE).read_text(encoding="utf-8")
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
    @pytest.mark.skipif(current_platform() not in ("linux", "windows"), reason="No official binary")
    def test_install(self):
        assert_install_succeeds(under_test(PKG))


class TestVerify:
    @pytest.mark.verify
    @pytest.mark.skipif(current_platform() not in ("linux", "windows"), reason="No official binary")
    def test_version(self):
        result = subprocess.run(
            ["fclones", "--version"], capture_output=True, text=True,
            check=True, timeout=15,
        )
        assert f"fclones {VERSION}" in result.stdout

    @pytest.mark.verify
    @pytest.mark.skipif(current_platform() not in ("linux", "windows"), reason="No official binary")
    def test_registration(self):
        assert_xvm_registered(PKG)

    @pytest.mark.verify
    @pytest.mark.skipif(current_platform() not in ("linux", "windows"), reason="No official binary")
    def test_groups_duplicates_without_modifying_files(self, tmp_path):
        for name, content in (("first.txt", "duplicate"), ("second.txt", "duplicate"), ("unique.txt", "different")):
            (tmp_path / name).write_text(content, encoding="utf-8")
        result = subprocess.run(
            ["fclones", "group", "--format", "fdupes", str(tmp_path)],
            capture_output=True, text=True, check=True, timeout=20,
        )
        assert "first.txt" in result.stdout and "second.txt" in result.stdout
        assert "unique.txt" not in result.stdout
        assert sorted(p.name for p in tmp_path.iterdir()) == ["first.txt", "second.txt", "unique.txt"]
