"""Vivid's official release matrix, payload landing, and SubOS isolation."""
from pathlib import Path
import re
import shutil
import subprocess

import pytest

from tests.lib.xpkg_parser import parse_xpkg
from tests.lib.assertions import (
    assert_required_fields,
    assert_valid_spec,
    assert_valid_type,
    assert_no_typos,
    assert_valid_xvm_node_kinds,
    assert_no_exec_xvm,
    assert_no_bashrc_modification,
    assert_no_direct_path_modification,
    assert_uses_new_api,
    assert_no_direct_pkg_manager,
    assert_xim_add_succeeds,
    assert_install_succeeds,
    assert_xvm_registered,
)
from tests.lib.platform_utils import under_test, xlings_home

PKG_FILE = "pkgs/v/vivid.lua"
VERSION = "0.11.1"
ROOT = Path(__file__).resolve().parents[2]


def run_lua(script, *args):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    assert lua, "Lua 5.3+ is required for recipe tests"
    return subprocess.run(
        [lua, "-", *args], input=script, text=True, capture_output=True,
        cwd=ROOT, check=True,
    ).stdout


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
        assert_no_typos(PKG_FILE)
        assert meta.name == "vivid"
        assert meta.programs == ["vivid"]
        assert set(meta.platforms) == {"linux", "macosx", "windows"}

    @pytest.mark.static
    def test_official_matrix(self):
        run_lua(r'''
import = function() end
dofile(arg[1])
assert(package.spec == "2" and package.xvm_enable)
local expected = {
    linux = {
        x86_64 = "f1a80a39c75ceae43c4187f302e66c0a45d941ed1479456a0d5ddef665663181",
        aarch64 = "99bf6438b3403bc9255a83363fe5ed49a0f8bd86377a561420836af14dc8e9ee",
    },
    macosx = {
        x86_64 = "b10548ea09e54d3015fb348466d0c33356106e52e8848545dc5b40fbe57b5547",
        aarch64 = "82b23caf7c2fd0adeead0df197c76d5d997c57887a6265e7e63e729daec18570",
    },
    windows = {
        x86_64 = "759ccc28a7361c63e59ac28a8df91b45f97866809af46a2d743abd85515c11b8",
    },
}
local auto = package.extensions.autoupdate
assert(auto.source == "https://github.com/sharkdp/vivid/releases")
assert(auto.resources.CN == nil and auto.resources.GLOBAL.required == true)
for platform, hashes in pairs(expected) do
    local section = package.xpm[platform]
    assert(section.latest.ref == arg[2])
    local entry = section[arg[2]]
    assert(section.source:find("https://github.com/sharkdp/vivid/releases/download/", 1, true) == 1)
    for arch, digest in pairs(hashes) do
        assert(entry.sha256[arch] == digest)
        local url = section.source:gsub("%${version}", arg[2])
            :gsub("%${arch_alias}", entry.arch_alias and entry.arch_alias[arch] or arch)
            :gsub("%${arch}", arch)
        local update = auto.resources.GLOBAL.url[platform][arch]
            :gsub("%${tag}", "v" .. arg[2])
        assert(url == update, url .. " differs from " .. update)
    end
    for arch in pairs(entry.sha256) do assert(hashes[arch]) end
end
assert(package.xpm.linux[arg[2]].arch_alias.x86_64 == "x86_64-unknown-linux-musl")
assert(package.xpm.linux[arg[2]].arch_alias.aarch64 == "aarch64-unknown-linux-gnu")
assert(package.xpm.linux.deps.runtime[1] == "xim:glibc@>=2.39")
assert(package.xpm.linux.deps.runtime[2] == "xim:gcc-runtime@15.1.0")
assert(package.xpm.windows.deps == nil)
''', PKG_FILE, VERSION)

    @pytest.mark.static
    @pytest.mark.parametrize("target,suffix", [
        ("x86_64-unknown-linux-musl", ".tar.gz"),
        ("aarch64-unknown-linux-gnu", ".tar.gz"),
        ("x86_64-apple-darwin", ".tar.gz"),
        ("aarch64-apple-darwin", ".tar.gz"),
        ("x86_64-pc-windows-gnu", ".zip"),
    ])
    def test_payload_and_hooks(self, target, suffix):
        run_lua(r'''
import = function() end
winpath = assert(loadfile("libs/winpath.lua"))()
payload = assert(loadfile("libs/payload.lua"))()
dofile(arg[1])
local stem = "vivid-v0.11.1-" .. arg[2]
local windows = arg[3] == ".zip"
local exe = windows and "vivid.exe" or "vivid"
local files, dirs, added, removed = {}, {}, {}, {}
dirs["/cache/" .. stem] = true
pkginfo = {
    install_file = function() return "/cache/" .. stem .. arg[3] end,
    install_dir = function() return "/payload/vivid" end,
    name = function() return "vivid" end,
}
fs = { mkdir_p = function(p) dirs[p] = true end }
log = { info = function() end }
os.isfile = function(p) return files[p] == true end
os.isdir = function(p) return dirs[p] == true end
os.tryrm = function(p) dirs[p] = nil end
os.mv = function(src, dst)
    assert(src == "/cache/" .. stem and dst == "/payload/vivid")
    dirs[src], dirs[dst] = nil, true
    for _, f in ipairs({exe, "LICENSE-MIT", "LICENSE-APACHE"}) do
        files[dst .. "/" .. f] = true
    end
end
xvm = {
    add = function(name, opt) added[#added + 1] = {name, opt} end,
    remove = function(name) removed[#removed + 1] = name end,
}
assert(not installed())
assert(install() and installed())
for _, name in ipairs({exe, "LICENSE-MIT", "LICENSE-APACHE"}) do
    files["/payload/vivid/" .. name] = nil
    assert(not installed(), "accepted missing " .. name)
    files["/payload/vivid/" .. name] = true
end
assert(config() and #added == 1)
assert(added[1][1] == "vivid" and added[1][2].bindir == "/payload/vivid")
assert(uninstall() and #removed == 1 and removed[1] == "vivid")
-- A successful extractor command must not hide an empty payload.
payload.unpack = function() files["/payload/vivid/" .. exe] = nil end
local ok, err = pcall(install)
assert(not ok and tostring(err):find(exe, 1, true))
''', PKG_FILE, target, suffix)

    @pytest.mark.static
    def test_windows_fallback_extractor(self):
        run_lua(r'''
import = function() end
winpath = assert(loadfile("libs/winpath.lua"))()
payload = assert(loadfile("libs/payload.lua"))()
dofile(arg[1])
local files = {}
pkginfo = {
    name = function() return "vivid" end,
    install_file = function() return "C:/cache/vivid-v0.11.1-x86_64-pc-windows-gnu.zip" end,
    install_dir = function() return "C:/payload/vivid" end,
}
os.host = function() return "windows" end
os.getenv = function() return "C:\\Windows" end
os.isdir = function() return false end
os.isfile = function(p) return files[p] == true end
os.tryrm = function() end
fs = { mkdir_p = function() end }
log = { info = function() end }
system = { exec = function(cmd)
    assert(cmd:find("C:\\Windows\\System32\\tar.exe", 1, true) == 1)
    assert(cmd:find("--strip-components=1", 1, true))
    for _, f in ipairs({"vivid.exe", "LICENSE-MIT", "LICENSE-APACHE"}) do
        files["C:/payload/vivid/" .. f] = true
    end
end }
assert(install() and installed())
''', PKG_FILE)


class TestIsolation:
    @pytest.mark.isolation
    def test_subos_only(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        source = (ROOT / PKG_FILE).read_text()
        imports = re.findall(r'import\("([^"]+)"\)', source)
        assert set(imports) == {
            "xim.libxpkg.pkginfo", "xim.libxpkg.xvm", "xim.pkgindex.payload",
        }
        assert not re.search(r'\b(?:path\.|os\.host\(|is_host\(|raise\()', source)
        assert "os.setenv" not in source and "os.addenv" not in source


class TestIndex:
    @pytest.mark.index
    def test_register(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test("vivid", VERSION), timeout=180)


class TestVerify:
    @pytest.mark.verify
    def test_generate_colors(self):
        home = Path(xlings_home())
        shims = list((home / "subos").glob("*/bin/vivid"))
        shims += list((home / "subos").glob("*/bin/vivid.exe"))
        assert shims, "vivid shim not installed in the isolated home"
        command = str(shims[0])
        version = subprocess.run([command, "--version"], text=True, capture_output=True, check=True)
        assert VERSION in version.stdout
        themes = subprocess.run([command, "themes"], text=True, capture_output=True, check=True)
        assert "molokai" in themes.stdout
        generated = subprocess.run([command, "generate", "molokai"], text=True, capture_output=True, check=True)
        assert "di=" in generated.stdout and ":" in generated.stdout
        assert_xvm_registered("vivid")
