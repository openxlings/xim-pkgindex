"""Gobuster resources, archive landing, isolation and offline CLI checks."""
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
    assert_no_typos,
    assert_required_fields,
    assert_uses_new_api,
    assert_valid_spec,
    assert_valid_type,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "gobuster"
PKG_FILE = "pkgs/g/gobuster.lua"
ROOT = Path(__file__).resolve().parents[2]


def _lua(script, *args):
    command = shutil.which("lua5.4") or shutil.which("lua")
    if not command:
        pytest.skip("Lua interpreter unavailable")
    return subprocess.run(
        [command, "-", *map(str, args)], input=script,
        capture_output=True, text=True, check=True, cwd=ROOT, timeout=15,
    ).stdout


def _xlings(*args):
    suffix = ".exe" if os.name == "nt" else ""
    binary = Path(xlings_home()) / "bin" / ("xlings" + suffix)
    command = str(binary) if binary.is_file() else shutil.which("xlings")
    assert command, "xlings is required for index and native checks"
    proc = subprocess.run(
        [command, *args], capture_output=True, text=True,
        encoding="utf-8", errors="replace", timeout=180,
    )
    output = proc.stdout + proc.stderr
    assert proc.returncode == 0 and "[error]" not in output.lower(), output
    return output


def _gobuster(*args):
    suffix = ".exe" if os.name == "nt" else ""
    subos = os.environ.get("XLINGS_TEST_SUBOS", "default")
    shim = Path(xlings_home()) / "subos" / subos / "bin" / (PKG + suffix)
    assert shim.is_file(), f"Missing gobuster shim: {shim}"
    return subprocess.run(
        [str(shim), *args], capture_output=True, text=True,
        encoding="utf-8", errors="replace", timeout=15,
    )


class TestStatic:
    @pytest.mark.static
    def test_metadata(self):
        meta = parse_xpkg(PKG_FILE)
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_config_registers_package_name(meta)
        assert_no_typos(PKG_FILE)
        assert meta.spec == "2"
        assert set(meta.platforms) == {"linux", "macosx", "windows"}

    @pytest.mark.static
    def test_six_authoritative_resources(self):
        _lua(r'''
function import() end
assert(loadfile(arg[1]))()
assert(package.licenses[1] == "Apache-2.0")
assert(package.archs[1] == "x86_64" and package.archs[2] == "aarch64")
local hashes = {
    Linux = {x86_64 = "c8a8c6a966eeb011d682a0ef2305a3e3a86b8b3fabe744350c00a766cc0f8021",
             aarch64 = "84b175ae5ae770efddb3e675b0e24e56ef0f484a0d751beff0b0629e52c7f4da"},
    Darwin = {x86_64 = "f98ff2425bb1fda031556e1459ee86160a539464274a785cb203524fc8121df3",
              aarch64 = "dc37fdfcb67db44e90f54db785218e2ed4ba4fe7552979f9032c6cc8df93d94e"},
    Windows = {x86_64 = "677abe8e56c5455804225ad2264dc6e9981e99673ef3ccd6a2fa2af8a2e92aba",
               aarch64 = "14ca560d798c200f264498f5f7598020fc6c42c47ae752258862cd71c7a70a24"},
}
for platform, upstream in pairs({linux = "Linux", macosx = "Darwin", windows = "Windows"}) do
    local p = assert(package.xpm[platform])
    local version = assert(p.latest.ref)
    assert(version == "3.8.2")
    local entry = assert(p[version])
    for arch, alias in pairs({x86_64 = "x86_64", aarch64 = "arm64"}) do
        assert(entry.arch_alias[arch] == alias)
        assert(entry.sha256[arch] == hashes[upstream][arch])
        local url = p.source:gsub("%${version}", version):gsub("%${arch_alias}", alias)
        local ext = platform == "windows" and ".zip" or ".tar.gz"
        assert(url == "https://github.com/OJ/gobuster/releases/download/v3.8.2/gobuster_" .. upstream .. "_" .. alias .. ext)
    end
end
''', PKG_FILE)

    @pytest.mark.static
    def test_archive_landing_and_missing_files(self, tmp_path):
        for name in ("downloads", "install"):
            (tmp_path / name).mkdir()
        _lua(r'''
function import() end
local root = arg[2]
local src, dst = root .. "/downloads", root .. "/install"
local archive, host = "", "linux"
local function write(file, value)
    local f = assert(io.open(file, "wb")); assert(f:write(value)); f:close()
end
local function read(file)
    local f = assert(io.open(file, "rb")); local value = f:read("*a"); f:close(); return value
end
os.isfile = function(file)
    local f = io.open(file, "rb"); if f then f:close(); return true end; return false
end
os.isdir = function() return false end
os.host = function() return host end
os.tryrm = function(dir)
    assert(dir == dst)
    for _, f in ipairs({"gobuster", "gobuster.exe", "LICENSE", "README.md"}) do os.remove(dir .. "/" .. f) end
end
os.mv = function(from, to) assert(os.rename(from, to)) end
fs = {mkdir_p = function(dir) assert(dir == dst) end}
log = {info = function() end}
pkginfo = {
    install_file = function() return archive end,
    install_dir = function() return dst end,
    name = function() return "gobuster" end,
}
local added, removed, unpacked = 0, 0, 0
system = {exec = function(command)
    if host == "windows" then
        assert(command:find("\\System32\\tar.exe", 1, true))
        unpacked = unpacked + 1
        for _, file in ipairs({"gobuster.exe", "LICENSE", "README.md"}) do write(dst .. "/" .. file, file) end
    else
        assert(command == 'chmod +x "' .. dst .. '/gobuster"')
    end
end}
xvm = {
    add = function(name, opt) assert(name == "gobuster" and opt.bindir == dst); added = added + 1 end,
    remove = function(name) assert(name == "gobuster"); removed = removed + 1 end,
}
winpath = assert(loadfile("libs/winpath.lua"))()
payload = assert(loadfile("libs/payload.lua"))()
assert(loadfile(arg[1]))()
assert(not installed())
for _, target in ipairs({"Linux_x86_64", "Linux_arm64", "Darwin_x86_64", "Darwin_arm64", "Windows_x86_64", "Windows_arm64"}) do
    host = target:match("^Windows") and "windows" or "linux"
    local exe = host == "windows" and "gobuster.exe" or "gobuster"
    archive = src .. "/gobuster_" .. target .. (host == "windows" and ".zip" or ".tar.gz")
    for _, file in ipairs({exe, "LICENSE", "README.md"}) do write(src .. "/" .. file, target .. file) end
    assert(install() and installed())
    assert(read(dst .. "/" .. exe) == target .. exe)
    for _, file in ipairs({exe, "LICENSE", "README.md"}) do
        os.remove(dst .. "/" .. file)
        assert(not installed(), "missing " .. file .. " must invalidate installation")
        write(dst .. "/" .. file, target .. file)
    end
    assert(config() and uninstall())
end
archive, host = src .. "/gobuster_Windows_arm64.zip", "windows"
assert(install() and installed() and unpacked == 1)
os.tryrm(dst)
archive, host = src .. "/gobuster_Linux_x86_64.tar.gz", "linux"
local ok, err = pcall(install)
assert(not ok and tostring(err):find("extracted binary not found", 1, true))
write(src .. "/gobuster", "binary only")
ok, err = pcall(install)
assert(not ok and tostring(err):find("LICENSE", 1, true) and tostring(err):find("README.md", 1, true))
assert(not installed())
assert(added == 6 and removed == 6)
''', PKG_FILE, tmp_path)


class TestIsolation:
    @pytest.mark.isolation
    def test_isolation(self):
        for assertion in (
            assert_no_exec_xvm, assert_no_bashrc_modification,
            assert_no_direct_path_modification, assert_no_direct_pkg_manager,
            assert_uses_new_api,
        ):
            assertion(PKG_FILE)
        source = (ROOT / PKG_FILE).read_text()
        assert not re.search(r'\b(?:path\.|is_host\(|os\.host\(|try\s*\{|raise\()', source)


class TestIndex:
    @pytest.mark.index
    def test_register_and_search(self):
        _xlings("config", "--add-xpkg", str(ROOT / PKG_FILE))
        overlay = Path(xlings_home()) / "data" / "xim-pkgindex-local"
        shutil.copytree(ROOT / "libs", overlay / "libs", dirs_exist_ok=True)
        assert re.search(r"\b(?:local|xim):gobuster\b", _xlings("search", PKG))


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        _xlings("install", under_test(PKG), "-y")


class TestVerify:
    @pytest.mark.verify
    def test_version_and_help(self):
        version = os.environ.get("XLINGS_TEST_VERSION", "3.8.2")
        proc = _gobuster("--version")
        assert proc.returncode == 0, proc.stderr
        assert f"gobuster version {version}" in proc.stdout
        proc = _gobuster("--help")
        assert proc.returncode == 0, proc.stderr
        assert "Uses directory/file enumeration mode" in proc.stdout
        assert "Uses DNS subdomain enumeration mode" in proc.stdout

    @pytest.mark.verify
    def test_offline_required_flags_validation(self):
        # No URL or wordlist: parsing fails before any network operation.
        proc = _gobuster("dir")
        assert proc.returncode != 0
        assert 'Required flags "url, wordlist" not set' in proc.stdout + proc.stderr
