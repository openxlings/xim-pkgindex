"""Tests for the genact package."""
import os
from pathlib import Path
import re
import shutil
import subprocess

import pytest

from tests.lib.xpkg_parser import parse_xpkg
from tests.lib.assertions import (
    assert_command_output,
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
    assert_xvm_shim_exists,
)
from tests.lib.platform_utils import under_test, xlings_home

PKG = "genact"
PKG_FILE = "pkgs/g/genact.lua"
VERSION = "1.6.0"
REPO = Path(__file__).resolve().parents[2]


def _run_lua(script: str, *args: str) -> str:
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter is unavailable")
    return subprocess.run(
        [lua, "-", *args], input=script, text=True, capture_output=True,
        check=True, cwd=REPO,
    ).stdout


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
        assert_valid_xvm_node_kinds(meta)
        assert_config_registers_package_name(meta)
        assert_no_typos(PKG_FILE)
        for platform in ("linux", "macosx", "windows"):
            assert_platform_supported(meta, platform)

    @pytest.mark.static
    def test_release_matrix_and_autoupdate(self):
        _run_lua(
            r'''
function import() end
dofile(arg[1])
assert(package.name == "genact")
assert(package.ci and package.ci.mirror == true)
local auto = assert(package.extensions and package.extensions.autoupdate)
assert(auto.source == "https://github.com/svenstaro/genact/releases")
assert(auto.resources.GLOBAL.required == true)
local expected = {
    linux = {
        x86_64 = "genact-1.6.0-x86_64-unknown-linux-musl",
        aarch64 = "genact-1.6.0-aarch64-unknown-linux-musl",
    },
    macosx = { x86_64 = "genact-1.6.0-x86_64-apple-darwin" },
    windows = { x86_64 = "genact-1.6.0-x86_64-pc-windows-msvc.exe" },
}
local hashes = {
    linux = {
        x86_64 = "ce6ad0615dc0b767194ffa86aeae78d04bfdda42909e465ce69b846e81903a48",
        aarch64 = "aff55a2adcfff6cafe530d1629d4a7d58332682b2b7bc7f8f405e7d9e44d7e1a",
    },
    macosx = { x86_64 = "4b02f8f2d7383d41a07aa96b9c48ee6556fa61f5f457c90ee5980ebcee8686c6" },
    windows = { x86_64 = "3cb0c7059786e8110d837675f0ec9a2178609c56f3b1aa1d2b773f8cb9bcfb61" },
}
local count = 0
for platform, arches in pairs(expected) do
    local section = assert(package.xpm[platform])
    assert(section.latest.ref == "1.6.0")
    local version = assert(section["1.6.0"])
    for arch, basename in pairs(arches) do
        local digest = assert(version.sha256[arch])
        assert(digest == hashes[platform][arch] and #digest == 64)
        local xpm_url = section.source:gsub("${version}", "1.6.0"):gsub("${arch}", arch)
        assert(xpm_url:sub(-#basename) == basename)
        local au = assert(auto.resources.GLOBAL.url[platform][arch])
        local au_url = au:gsub("${tag}", "v1.6.0"):gsub("${version}", "1.6.0")
        assert(au_url == xpm_url)
        count = count + 1
    end
    for arch in pairs(version.sha256) do assert(arches[arch]) end
end
assert(count == 4)
assert(package.xpm.windows.deps.runtime[1] == "xim:vcruntime")
assert(package.xpm.macosx["1.6.0"].sha256.aarch64 == nil)
assert(package.xpm.windows["1.6.0"].sha256.aarch64 == nil)
''',
            PKG_FILE,
        )

    @pytest.mark.static
    def test_hooks_move_bare_binary_and_copy_windows_crt(self):
        _run_lua(
            r'''
function import() end
local files, dirs, execs, xvm_calls = {}, {}, {}, {}
local current_os = nil
local install_file = ""
local install_dir = ""
pkginfo = {
    install_file = function() return install_file end,
    install_dir = function() return install_dir end,
    dep_install_dir = function(name)
        assert(name == "xim:vcruntime")
        return "/deps/vcruntime"
    end,
}
fs = {
    mkdir_p = function(p) dirs[p] = true end,
    files = function(p)
        assert(p == "/deps/vcruntime/bin")
        return { "/deps/vcruntime/bin/vcruntime140.dll", "/deps/vcruntime/bin/msvcp140.dll" }
    end,
}
system = { exec = function(cmd) execs[#execs + 1] = cmd end }
xvm = {
    add = function(name, opts) xvm_calls[#xvm_calls + 1] = {"add", name, opts} end,
    remove = function(name) xvm_calls[#xvm_calls + 1] = {"remove", name} end,
}
os.getenv = function(name) return name == "OS" and current_os or nil end
os.isfile = function(p) return files[p] == true end
os.tryrm = function(p)
    dirs[p] = nil
    for name in pairs(files) do if name:sub(1, #p) == p then files[name] = nil end end
end
os.mv = function(src, dst)
    assert(files[src], "source was not moved: " .. src)
    files[src] = nil
    files[dst] = true
end
os.cp = function(src, dst)
    assert(files[src], "CRT source was not copied: " .. src)
    files[dst] = true
end

dofile(arg[1])
-- A raw POSIX release asset is renamed to the stable xvm program name.
install_file = "/cache/genact-1.6.0-x86_64-unknown-linux-musl"
install_dir = "/store/genact/1.6.0"
files[install_file] = true
assert(not installed())
assert(install() and files[install_dir .. "/genact"])
assert(#execs == 1 and execs[1] == 'chmod +x "/store/genact/1.6.0/genact"')
assert(installed())
files[install_dir .. "/genact"] = nil
assert(not installed())

-- Windows gets the .exe name and the imported CRT beside it, without chmod.
files, execs = {}, {}
current_os = "Windows_NT"
install_file = "C:/cache/genact-1.6.0-x86_64-pc-windows-msvc.exe"
install_dir = "C:/store/genact/1.6.0"
files[install_file] = true
files["/deps/vcruntime/bin/vcruntime140.dll"] = true
files["/deps/vcruntime/bin/msvcp140.dll"] = true
assert(install() and files[install_dir .. "/genact.exe"])
assert(files[install_dir .. "/vcruntime140.dll"] and files[install_dir .. "/msvcp140.dll"])
assert(#execs == 0 and installed())
files[install_dir .. "/vcruntime140.dll"] = nil
assert(not installed(), "missing CRT must make installed() false")
assert(config() and xvm_calls[1][1] == "add" and xvm_calls[1][2] == "genact")
assert(xvm_calls[1][3].bindir == install_dir)
assert(uninstall() and xvm_calls[2][1] == "remove" and xvm_calls[2][2] == "genact")
''',
            PKG_FILE,
        )


class TestIsolation:
    @pytest.mark.isolation
    def test_subos_compliance(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        source = (REPO / PKG_FILE).read_text(encoding="utf-8")
        assert not re.search(r"\b(?:path\.|is_host\(|os\.host\(|raise\()", source)
        assert set(re.findall(r'import\("([^"]+)"\)', source)) <= {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.system", "xim.libxpkg.xvm",
        }


class TestIndex:
    @pytest.mark.index
    def test_xim_add(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test(PKG, VERSION), timeout=180)


class TestVerify:
    @pytest.fixture
    def shim(self):
        suffix = ".exe" if os.name == "nt" else ""
        base = Path(xlings_home()) / "subos"
        subos = os.environ.get("XLINGS_TEST_SUBOS")
        if not subos:
            subos = "current" if (base / "current").exists() else "default"
        path = base / subos / "bin" / (PKG + suffix)
        assert path.is_file(), f"missing genact shim: {path}"
        return path

    @pytest.mark.verify
    def test_list_modules(self, shim):
        result = subprocess.run(
            [str(shim), "--list-modules"], capture_output=True, text=True,
            timeout=15, check=True,
        )
        assert "cargo" in result.stdout
        assert "uv" in result.stdout

    @pytest.mark.verify
    def test_limited_module_exits(self, shim):
        result = subprocess.run(
            [str(shim), "--modules", "cargo", "--exit-after-time", "1s",
             "--instant-print-lines", "1"], capture_output=True, text=True,
            timeout=15, check=True,
        )
        assert result.returncode == 0

    @pytest.mark.verify
    def test_xvm_registered(self):
        assert_xvm_registered(PKG)
        assert_xvm_shim_exists(PKG)

    @pytest.mark.verify
    @pytest.mark.skipif(os.name != "nt", reason="Windows CRT check")
    def test_windows_crt_is_app_local(self):
        version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        namespace = "local-x-genact" if under_test(PKG).startswith("local:") else "xim-x-genact"
        payload = Path(xlings_home()) / "data" / "xpkgs" / namespace / version
        assert (payload / "genact.exe").is_file()
        assert (payload / "vcruntime140.dll").is_file()
