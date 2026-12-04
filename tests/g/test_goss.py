"""Tests for the goss package recipe and its offline validation workflow."""
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile

import pytest

from tests.lib.assertions import (
    assert_config_registers_package_name,
    assert_install_succeeds,
    assert_no_bashrc_modification,
    assert_uninstall_succeeds,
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
from tests.lib.platform_utils import skip_if_not, under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "goss"
PKG_FILE = "pkgs/g/goss.lua"
VERSION = "0.4.10"
ROOT = Path(__file__).resolve().parents[2]


def _lua(script, *args):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter is unavailable")
    return subprocess.run(
        [lua, "-", *map(str, args)], input=script, text=True,
        capture_output=True, check=True, cwd=ROOT,
    ).stdout


def _shim():
    suffix = ".exe" if os.name == "nt" else ""
    base = Path(xlings_home()) / "subos"
    subos = os.environ.get("XLINGS_TEST_SUBOS")
    if not subos:
        subos = "current" if (base / "current").is_dir() else "default"
    path = base / subos / "bin" / (PKG + suffix)
    assert path.is_file(), f"Missing installed goss shim: {path}"
    return path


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
    def test_verified_release_matrix_and_autoupdate(self):
        _lua(
            r'''
import = function() end
dofile(arg[1])
assert(package.spec == "2")
assert(package.ci and package.ci.mirror == true)
assert(package.xvm_enable and package.programs[1] == "goss")
local auto = assert(package.extensions.autoupdate)
assert(auto.source == "https://github.com/goss-org/goss/releases")
assert(auto.resources.GLOBAL.required == true and auto.resources.CN == nil)
local expected = {
    linux = {x86_64 = "x86_64", aarch64 = "arm64"},
    macosx = {x86_64 = "x86_64", aarch64 = "arm64"},
    windows = {x86_64 = "x86_64"},
}
local count = 0
for platform, arches in pairs(expected) do
    local p = assert(package.xpm[platform])
    assert(p.latest and p.latest.ref == "0.4.10")
    local v = assert(p["0.4.10"])
    for arch, alias in pairs(arches) do
        assert(v.arch_alias[arch] == alias)
        local hash = assert(v.sha256[arch])
        assert(#hash == 64 and hash:match("^[0-9a-f]+$"))
        local resolved = p.source:gsub("%${version}", "0.4.10")
            :gsub("%${arch_alias}", alias)
        local expected_url = "https://github.com/goss-org/goss/releases/download/v0.4.10/goss_0.4.10_"
            .. (platform == "macosx" and "darwin" or platform) .. "_" .. alias
            .. (platform == "windows" and ".zip" or ".tar.gz")
        assert(resolved == expected_url, resolved)
        local updater = assert(auto.resources.GLOBAL.url[platform][arch])
        assert(updater:gsub("%${tag}", "v0.4.10"):gsub("%${version}", "0.4.10") == resolved)
        count = count + 1
    end
    for arch in pairs(v.sha256) do assert(arches[arch], "unexpected arch " .. arch) end
end
assert(count == 5)
assert(package.xpm.windows["0.4.10"].sha256.aarch64 == nil)
''',
            PKG_FILE,
        )

    @pytest.mark.static
    def test_hooks_extract_flat_archives_and_require_payload(self):
        _lua(
            r'''
import = function() end
winpath = assert(loadfile("libs/winpath.lua"))()
payload = assert(loadfile("libs/payload.lua"))()
log = {info = function() end}
dofile(arg[1])
local files, dirs, calls, adds, removes = {}, {}, {}, {}, {}
local host = "linux"
local archive = "/cache/goss_0.4.10_linux_x86_64.tar.gz"
local destination = "/xpkgs/goss/0.4.10"
local function put(path) files[path] = true end
os.host = function() return host end
os.getenv = function(name) return name == "SystemRoot" and "C:\\\\Windows" or nil end
os.isfile = function(path) return files[path] == true or path == archive end
os.isdir = function(path) return dirs[path] == true end
os.tryrm = function(path) dirs[path] = nil end
fs = {mkdir_p = function(path) dirs[path] = true end}
pkginfo = {
    name = function() return "goss" end,
    install_file = function() return archive end,
    install_dir = function() return destination end,
}
system = {exec = function(command)
    calls[#calls + 1] = command
    if command:match("^tar %-xzf") then
        put(destination .. "/goss"); put(destination .. "/LICENSE"); put(destination .. "/README.md")
    elseif command:match("^chmod") then
        assert(command == 'chmod +x "' .. destination .. '/goss"')
    else
        assert(command:find("System32", 1, true) and command:find("tar.exe", 1, true))
        put(destination .. "/goss.exe"); put(destination .. "/LICENSE"); put(destination .. "/README.md")
    end
end}
xvm = {
    add = function(name, options) adds[#adds + 1] = {name, options} end,
    remove = function(name) removes[#removes + 1] = name end,
}
assert(not installed())
assert(install() and installed())
assert(#calls == 2 and calls[1] == 'tar -xzf "' .. archive .. '" -C "' .. destination .. '"')
assert(config() and adds[1][1] == "goss" and adds[1][2].bindir == destination)
assert(uninstall() and removes[1] == "goss")
files, calls, adds, removes = {}, {}, {}, {}
host = "windows"
archive = "C:/cache/goss_0.4.10_windows_x86_64.zip"
assert(not installed())
assert(install() and installed())
assert(#calls == 1 and calls[1]:find("System32", 1, true) and calls[1]:find("tar.exe", 1, true))
files[destination .. "/README.md"] = nil
assert(not installed(), "missing README must invalidate the package")
''',
            PKG_FILE,
        )


class TestIsolation:
    @pytest.mark.isolation
    @pytest.mark.parametrize("check", [
        assert_no_exec_xvm,
        assert_no_bashrc_modification,
        assert_no_direct_path_modification,
        assert_no_direct_pkg_manager,
        assert_uses_new_api,
    ])
    def test_subos_compliance(self, check):
        check(PKG_FILE)

    @pytest.mark.isolation
    def test_portable_api_boundary(self):
        source = (ROOT / PKG_FILE).read_text(encoding="utf-8")
        assert set(re.findall(r'import\("([^"]+)"\)', source)) <= {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.system",
            "xim.libxpkg.xvm", "xim.pkgindex.payload",
        }
        assert not re.search(r"\b(?:path\.|is_host\(|os\.host\(|try\s*\{|raise\()", source)


class TestIndex:
    @pytest.mark.index
    def test_xim_add(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test(PKG, VERSION), timeout=180)


class TestVerify:
    @pytest.mark.verify
    def test_version(self):
        expected = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        result = subprocess.run(
            [str(_shim()), "--version"], capture_output=True, text=True,
            encoding="utf-8", check=True, timeout=15,
        )
        assert expected in (result.stdout + result.stderr)

    @pytest.mark.verify
    def test_xvm_registered(self):
        assert_xvm_registered(PKG)

    @pytest.mark.verify
    @skip_if_not("linux")
    def test_offline_file_and_command_validation(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            marker = root / "marker"
            marker.touch()
            spec = root / "goss.yaml"
            spec.write_text(
                "file:\n"
                f"  {marker}:\n"
                "    exists: true\n"
                "command:\n"
                "  printf hello:\n"
                "    exit-status: 0\n"
                "    stdout:\n"
                "    - hello\n",
                encoding="utf-8",
            )
            result = subprocess.run(
                [str(_shim()), "validate", "--gossfile", str(spec)],
                capture_output=True, text=True, encoding="utf-8", timeout=30,
            )
            assert result.returncode == 0, result.stdout + result.stderr
            assert "Failed: 0" in result.stdout


class TestUninstall:
    @pytest.mark.lifecycle
    def test_remove(self):
        assert_uninstall_succeeds(under_test(PKG, VERSION))
        suffix = ".exe" if os.name == "nt" else ""
        base = Path(xlings_home()) / "subos"
        subos = os.environ.get("XLINGS_TEST_SUBOS")
        if not subos:
            subos = "current" if (base / "current").is_dir() else "default"
        shim = base / subos / "bin" / (PKG + suffix)
        assert not shim.exists() and not shim.is_symlink(), f"Leftover goss shim: {shim}"
