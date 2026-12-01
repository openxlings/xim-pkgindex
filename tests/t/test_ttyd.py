"""Tests for the ttyd package."""
import os
from pathlib import Path
import re
import shutil
import subprocess

import pytest

from tests.lib.assertions import (
    assert_command_output,
    assert_config_registers_package_name,
    assert_install_succeeds,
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
    assert_xim_add_succeeds,
    assert_xvm_registered,
    assert_xvm_shim_exists,
)
from tests.lib.platform_utils import skip_if_not, under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg


PKG = "ttyd"
PKG_FILE = "pkgs/t/ttyd.lua"
VERSION = "1.7.7"
REPO = Path(__file__).resolve().parents[2]


def _run_lua(script: str, *args: str) -> str:
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter is unavailable")
    return subprocess.run(
        [lua, "-", *args],
        input=script,
        text=True,
        capture_output=True,
        check=True,
        cwd=REPO,
    ).stdout


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_required_fields(self, meta):
        assert_required_fields(meta)

    @pytest.mark.static
    def test_valid_spec(self, meta):
        assert_valid_spec(meta)
        assert meta.spec == "2"

    @pytest.mark.static
    def test_valid_type(self, meta):
        assert_valid_type(meta)

    @pytest.mark.static
    def test_no_typos(self):
        assert_no_typos(PKG_FILE)

    @pytest.mark.static
    def test_valid_xvm_node_kinds(self, meta):
        assert_valid_xvm_node_kinds(meta)

    @pytest.mark.static
    def test_config_registers_package_name(self, meta):
        assert_config_registers_package_name(meta)

    @pytest.mark.static
    def test_linux_resources_and_autoupdate(self, meta):
        assert set(meta.platforms.keys()) == {"linux"}
        assert meta.programs == ["ttyd"]
        assert meta.has_xvm_enable
        assert meta.has_installed
        assert meta.has_install
        assert meta.has_config
        assert meta.has_uninstall

        _run_lua(
            r'''
import = function() end
assert(loadfile(arg[1]))()
assert(package.spec == "2")
assert(package.name == "ttyd")
assert(package.type == "package")
assert(package.archs[1] == "x86_64" and package.archs[2] == "aarch64")
assert(package.programs and #package.programs == 1 and package.programs[1] == "ttyd")
assert(package.xpm.macosx == nil and package.xpm.windows == nil)

local au = assert(package.extensions and package.extensions.autoupdate)
assert(au.source == "https://github.com/tsl0922/ttyd/releases")
local global_au = assert(au.resources and au.resources.GLOBAL)
assert(global_au.required == true)
assert(au.resources.CN == nil, "no unverified CN mirror")
local url_map = assert(global_au.url and global_au.url.linux)
local linux = assert(package.xpm.linux)
assert(linux.latest and linux.latest.ref == "1.7.7")
local entry = assert(linux[linux.latest.ref])
assert(linux.source.GLOBAL == "https://github.com/tsl0922/ttyd/releases/download/${version}/ttyd.${arch}")
local expected = {
    x86_64 = "8a217c968aba172e0dbf3f34447218dc015bc4d5e59bf51db2f2cd12b7be4f55",
    aarch64 = "b38acadd89d1d396a0f5649aa52c539edbad07f4bc7348b27b4f4b7219dd4165",
}
for arch, digest in pairs(expected) do
    assert(entry.sha256 and entry.sha256[arch] == digest, "bad SHA256 for " .. arch)
    local auto = assert(url_map[arch])
    assert(auto:find("${tag}", 1, true), "autoupdate must use ${tag}")
    local resolved_auto = auto:gsub("%${tag}", "1.7.7")
    local resolved_xpm = linux.source.GLOBAL:gsub("%${version}", "1.7.7"):gsub("%${arch}", arch)
    assert(resolved_auto == resolved_xpm, "autoupdate/xpm URL mismatch for " .. arch)
end
for arch in pairs(entry.sha256) do
    assert(expected[arch], "unexpected architecture " .. arch)
end
''',
            PKG_FILE,
        )

    @pytest.mark.static
    def test_hooks_move_raw_binary_and_register_xvm(self):
        _run_lua(
            r'''
local files, dirs, moved, execs, xvm_calls = {}, {}, {}, {}, {}
local current_file = "/cache/ttyd.x86_64"
local current_dir = "/store/xpkgs/xim-x-ttyd/1.7.7"

local modules = {
    ["xim.libxpkg.fs"] = function()
        fs = { mkdir_p = function(dir) dirs[dir] = true end }
    end,
    ["xim.libxpkg.pkginfo"] = function()
        pkginfo = {
            install_file = function() return current_file end,
            install_dir = function() return current_dir end,
        }
    end,
    ["xim.libxpkg.system"] = function()
        system = { exec = function(command) table.insert(execs, command) end }
    end,
    ["xim.libxpkg.xvm"] = function()
        xvm = {
            add = function(name, options) table.insert(xvm_calls, {"add", name, options}) end,
            remove = function(name) table.insert(xvm_calls, {"remove", name}) end,
        }
    end,
}
function import(name)
    assert(modules[name], "unexpected import: " .. name)
    modules[name]()
end
os.isfile = function(path) return files[path] == true end
os.tryrm = function(dir)
    dirs[dir] = nil
    for path in pairs(files) do
        if path:sub(1, #dir) == dir then files[path] = nil end
    end
end
os.mv = function(src, dst)
    assert(files[src], "missing source: " .. src)
    files[src] = nil
    files[dst] = true
    table.insert(moved, {src, dst})
end
assert(loadfile(arg[1]))()

assert(not installed())
files[current_file] = true
assert(install() == true)
assert(dirs[current_dir] == true)
assert(files[current_dir .. "/ttyd"] == true)
assert(#moved == 1 and moved[1][1] == current_file and moved[1][2] == current_dir .. "/ttyd")
assert(#execs == 1 and execs[1] == 'chmod +x "' .. current_dir .. '/ttyd"')
assert(installed())

assert(config() == true)
assert(xvm_calls[1][1] == "add" and xvm_calls[1][2] == "ttyd")
assert(xvm_calls[1][3].bindir == current_dir)
assert(uninstall() == true)
assert(xvm_calls[2][1] == "remove" and xvm_calls[2][2] == "ttyd")

files = {}
current_file = "/cache/missing"
assert(not pcall(install), "install must reject a missing downloaded binary")
''',
            PKG_FILE,
        )


class TestIndex:
    @pytest.mark.index
    def test_xim_add(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestIsolation:
    @pytest.mark.isolation
    def test_no_exec_xvm(self):
        assert_no_exec_xvm(PKG_FILE)

    @pytest.mark.isolation
    def test_no_bashrc(self):
        assert_no_bashrc_modification(PKG_FILE)

    @pytest.mark.isolation
    def test_no_path_modification(self):
        assert_no_direct_path_modification(PKG_FILE)

    @pytest.mark.isolation
    def test_new_api(self):
        assert_uses_new_api(PKG_FILE)

    @pytest.mark.isolation
    def test_no_direct_pkg_manager(self):
        assert_no_direct_pkg_manager(PKG_FILE)

    @pytest.mark.isolation
    def test_portable_lua_and_libxpkg_only(self):
        src = (REPO / PKG_FILE).read_text(encoding="utf-8")
        assert set(re.findall(r'import\("([^"]+)"\)', src)) <= {
            "xim.libxpkg.fs",
            "xim.libxpkg.pkginfo",
            "xim.libxpkg.system",
            "xim.libxpkg.xvm",
        }
        assert not re.search(r"\b(?:path\.|is_host\(|os\.host\(|raise\()", src)


class TestLifecycle:
    @pytest.mark.lifecycle
    @skip_if_not("linux")
    def test_install(self):
        assert_install_succeeds(under_test(PKG), timeout=180)


@skip_if_not("linux")
class TestVerify:
    def _ttyd_bin(self):
        base = Path(xlings_home()) / "subos"
        names = []
        configured = os.environ.get("XLINGS_TEST_SUBOS")
        if configured:
            names.append(configured)
        names.extend(("current", "default"))
        for name in dict.fromkeys(names):
            candidate = base / name / "bin" / "ttyd"
            if candidate.is_file():
                return str(candidate)
        found = shutil.which("ttyd")
        assert found, "Missing installed ttyd shim in the isolated subos"
        return found

    @pytest.mark.verify
    def test_version(self):
        expected = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        assert_command_output(f'"{self._ttyd_bin()}" --version', contains=expected)

    @pytest.mark.verify
    def test_help(self):
        assert_command_output(
            f'"{self._ttyd_bin()}" --help',
            contains="ttyd is a tool for sharing terminal over the web",
        )

    @pytest.mark.verify
    def test_xvm_registered(self, monkeypatch):
        if not os.environ.get("XLINGS_TEST_SUBOS"):
            subos = "current" if (Path(xlings_home()) / "subos" / "current" / ".xlings.json").is_file() else "default"
            monkeypatch.setenv("XLINGS_TEST_SUBOS", subos)
        assert_xvm_registered(PKG)

    @pytest.mark.verify
    def test_shim(self):
        configured = os.environ.get("XLINGS_TEST_SUBOS")
        if configured:
            shim = Path(xlings_home()) / "subos" / configured / "bin" / "ttyd"
            assert shim.is_file(), f"shim not found at {shim}"
        else:
            assert_xvm_shim_exists(PKG)
