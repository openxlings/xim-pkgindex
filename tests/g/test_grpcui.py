"""Resource, isolation, and offline lifecycle checks for grpcui."""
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
    assert_valid_xvm_node_kinds,
    assert_xvm_registered,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG_FILE = "pkgs/g/grpcui.lua"
ROOT = Path(__file__).resolve().parents[2]


def run_xlings(*args):
    result = subprocess.run(
        ["xlings", *args], capture_output=True, text=True, timeout=120,
    )
    assert result.returncode == 0, result.stdout + result.stderr
    assert "[error]" not in (result.stdout + result.stderr).lower(), result.stdout + result.stderr
    return result.stdout + result.stderr


def run_lua(source):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter unavailable")
    subprocess.run([lua, "-", PKG_FILE], input=source, text=True, cwd=ROOT,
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
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)
        assert meta.spec == "2"
        assert meta.programs == ["grpcui"]
        assert set(meta.platforms) == {"linux", "macosx", "windows"}

    @pytest.mark.static
    def test_resource_matrix(self):
        run_lua(r'''
function import() end
assert(loadfile(arg[1]))()
local expected = {
    linux = { x86_64 = "linux_x86_64.tar.gz", aarch64 = "linux_arm64.tar.gz" },
    macosx = { x86_64 = "osx_x86_64.tar.gz", aarch64 = "osx_arm64.tar.gz" },
    windows = { x86_64 = "windows_x86_64.zip" },
}
local count = 0
for platform, arches in pairs(expected) do
    local p = assert(package.xpm[platform])
    assert(p.latest.ref == "1.5.4")
    local v = assert(p[p.latest.ref])
    for arch, suffix in pairs(arches) do
        local url = p.source:gsub("%${version}", p.latest.ref)
            :gsub("%${arch_alias}", assert(v.arch_alias[arch]))
        assert(url == "https://github.com/fullstorydev/grpcui/releases/download/v1.5.4/grpcui_1.5.4_" .. suffix)
        local hash = assert(v.sha256[arch])
        assert(#hash == 64 and hash:match("^[0-9a-f]+$"))
        count = count + 1
    end
    for arch in pairs(v.sha256) do assert(arches[arch], "unsupported architecture") end
end
assert(count == 5)
''')

    @pytest.mark.static
    def test_payload_and_registration_behavior(self):
        run_lua(r'''
function import() end
winpath = assert(loadfile("libs/winpath.lua"))()
payload = assert(loadfile("libs/payload.lua"))()
local files, calls, execs = {}, {}, {}
local archive, dir = "/download/grpcui.tar.gz", "/store/grpcui/1.5.4"
local host, extract_zip = "linux", true
pkginfo = {
    name = function() return "grpcui" end,
    install_dir = function() return dir end,
    install_file = function() return archive end,
}
fs = { mkdir_p = function() end }
log = { info = function() end }
os.isfile = function(p) return files[p] == true end
os.isdir = function() return false end
os.host = function() return host end
os.getenv = function(k) return k == "SystemRoot" and "C:\\Windows" or nil end
os.tryrm = function(d)
    for p in pairs(files) do
        if p:sub(1, #d + 1) == d .. "/" then files[p] = nil end
    end
end
os.mv = function(src, dst)
    assert(files[src], src)
    files[src], files[dst] = nil, true
end
system = { exec = function(cmd)
    table.insert(execs, cmd)
    if host == "windows" and extract_zip then
        files[dir .. "/grpcui.exe"], files[dir .. "/LICENSE"] = true, true
    end
end }
xvm = {
    add = function(n, opt) table.insert(calls, {"add", n, opt}) end,
    remove = function(n) table.insert(calls, {"remove", n}) end,
}
assert(loadfile(arg[1]))()
assert(not installed())
files["/download/grpcui"], files["/download/LICENSE"] = true, true
assert(install())
assert(installed())
assert(#execs == 1 and execs[1]:find("chmod +x", 1, true))
files[dir .. "/grpcui"] = nil
assert(not installed(), "a license alone is not an installed program")
local ok, err = pcall(install)
assert(not ok and err:find("executable not found", 1, true))
archive, dir, host = "C:/download/grpcui.zip", "C:/store/grpcui/1.5.4", "windows"
execs = {}
assert(install())
assert(installed())
assert(#execs == 1 and execs[1]:find("C:\\Windows\\System32\\tar.exe", 1, true))
files[dir .. "/LICENSE"] = nil
assert(not installed(), "both payload files are required")
extract_zip = false
ok, err = pcall(install)
assert(not ok and err:find("grpcui.exe", 1, true), "empty extraction must fail")
assert(config())
assert(calls[1][1] == "add" and calls[1][2] == "grpcui" and calls[1][3].bindir == dir)
assert(uninstall())
assert(calls[2][1] == "remove" and calls[2][2] == "grpcui")
''')


class TestIsolation:
    @pytest.mark.isolation
    @pytest.mark.parametrize("check", [
        assert_no_exec_xvm, assert_no_bashrc_modification,
        assert_no_direct_path_modification, assert_no_direct_pkg_manager,
        assert_uses_new_api,
    ])
    def test_isolation(self, check):
        check(PKG_FILE)

    @pytest.mark.isolation
    def test_portable_api(self, meta):
        assert set(meta.imports) <= {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.system",
            "xim.libxpkg.xvm", "xim.pkgindex.payload",
        }
        assert not re.search(r"\b(?:path\.|os\.host\(|is_host\(|try\s*\{|raise\()", meta.raw_content)


class TestIndex:
    @pytest.mark.index
    def test_registration(self):
        run_xlings("config", "--add-xpkg", str(ROOT / PKG_FILE))


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        run_xlings("install", under_test("grpcui"), "-y")


class TestVerify:
    @staticmethod
    def shim():
        subos = Path(xlings_home()) / "subos"
        names = [os.environ.get("XLINGS_TEST_SUBOS", "current"), "default"]
        suffix = ".exe" if os.name == "nt" else ""
        for name in names:
            shim = subos / name / "bin" / ("grpcui" + suffix)
            if shim.is_file():
                return shim
        pytest.fail(f"grpcui shim missing under {subos}")

    @pytest.mark.verify
    def test_version(self):
        result = subprocess.run([str(self.shim()), "-version"], capture_output=True,
                                text=True, check=True, timeout=15)
        version = os.environ.get("XLINGS_TEST_VERSION", "1.5.4")
        assert f"v{version}" in result.stdout + result.stderr

    @pytest.mark.verify
    def test_offline_help(self):
        result = subprocess.run([str(self.shim()), "-help"], capture_output=True,
                                text=True, timeout=15)
        assert result.returncode == 0
        assert "Starts a web server" in result.stdout + result.stderr

    @pytest.mark.verify
    def test_registration(self, monkeypatch):
        if not os.environ.get("XLINGS_TEST_SUBOS"):
            name = "current" if (Path(xlings_home()) / "subos/current").is_dir() else "default"
            monkeypatch.setenv("XLINGS_TEST_SUBOS", name)
        assert_xvm_registered("grpcui")
