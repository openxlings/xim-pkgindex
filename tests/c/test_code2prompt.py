"""Tests for the code2prompt package."""
import os
import re
import shutil
import subprocess
from pathlib import Path

import pytest

from tests.lib.xpkg_parser import parse_xpkg
from tests.lib.assertions import (
    assert_command_output,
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
from tests.lib.platform_utils import current_arch, current_platform, subos_bin_dir, under_test

PKG = "code2prompt"
PKG_FILE = "pkgs/c/code2prompt.lua"
VERSION = "4.2.0"
REPO = Path(__file__).resolve().parents[2]


def _run_lua(script, *args):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter is unavailable")
    result = subprocess.run(
        [lua, "-", *args],
        input=script,
        text=True,
        capture_output=True,
        cwd=REPO,
    )
    assert result.returncode == 0, f"Lua failed:\n{result.stderr}\n{result.stdout}"
    return result.stdout


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_required_fields_and_hooks(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert meta.spec == "2"
        assert_valid_type(meta)
        assert meta.name == PKG
        assert meta.programs == [PKG]
        assert meta.has_xvm_enable
        assert meta.has_installed
        assert meta.has_install
        assert meta.has_config
        assert meta.has_uninstall
        assert_valid_xvm_node_kinds(meta)

    @pytest.mark.static
    def test_release_assets_hashes_and_autoupdate(self, meta):
        assert set(meta.platforms) == {"linux", "macosx", "windows"}
        _run_lua(
            '''
import = function() end
dofile(arg[1])

local release = "https://github.com/mufeedvh/code2prompt/releases/download/"
local expected = {
    linux = {
        x86_64 = { "code2prompt-x86_64-unknown-linux-gnu", "69ff91f6e690de4814f38eb79d1fff5971d5a39bdc82b23ea784dcd450bf965f" },
    },
    macosx = {
        aarch64 = { "code2prompt-aarch64-apple-darwin", "23e78b3fca75c898e52b128276e8959e7f9524e7b9aced59521868c38b78e596" },
        x86_64 = { "code2prompt-x86_64-apple-darwin", "97f588d80f6bf39ad65b1440bc1c8e8ed125a276f87e3f08c0a62564d56dda57" },
    },
    windows = {
        x86_64 = { "code2prompt-x86_64-pc-windows-msvc.exe", "e3285c8b7319659c9e6fda4b63a1cb5d83e07b1688df83ed224fdb801d9da7d1" },
    },
}

assert(package.spec == "2")
assert(package.xvm_enable == true)
assert(#package.archs == 2 and package.archs[1] == "x86_64" and package.archs[2] == "aarch64")
assert(package.programs and #package.programs == 1 and package.programs[1] == "code2prompt")

local au = assert(package.extensions and package.extensions.autoupdate)
assert(au.source == "https://github.com/mufeedvh/code2prompt/releases")
local global = assert(au.resources and au.resources.GLOBAL)
assert(global.required == true)
local templates = assert(global.url)
local runtime = assert(package.xpm.linux.deps and package.xpm.linux.deps.runtime)
local runtime_set = {}
for _, dep in ipairs(runtime) do runtime_set[dep] = true end
assert(#runtime == 3)
assert(runtime_set["xim:glibc@>=2.39"] and runtime_set["xim:gcc-runtime@15.1.0"] and runtime_set["xim:zlib"])

local version = "4.2.0"
local count = 0
for platform, arches in pairs(expected) do
    local entry = assert(package.xpm[platform], "missing platform " .. platform)
    local ref = assert(entry.latest and entry.latest.ref)
    assert(ref == version, platform .. " latest ref mismatch")
    local resources = assert(entry[ref])
    for arch, asset in pairs(arches) do
        local resource = assert(resources[arch], "missing " .. platform .. "/" .. arch)
        assert(resource.url == release .. "v" .. version .. "/" .. asset[1], "wrong URL for " .. platform .. "/" .. arch)
        assert(resource.sha256 == asset[2], "wrong GitHub asset digest for " .. platform .. "/" .. arch)
        assert(#resource.sha256 == 64 and resource.sha256:match("^%x+$"))
        local template = assert(templates[platform] and templates[platform][arch])
        assert(template == release .. "${tag}/" .. asset[1], "autoupdate URL mismatch for " .. platform .. "/" .. arch)
        count = count + 1
    end
    for key in pairs(resources) do
        assert(arches[key], "unexpected architecture " .. platform .. "/" .. tostring(key))
    end
end
assert(count == 4)
''',
            PKG_FILE,
        )

    @pytest.mark.static
    def test_install_checks_and_places_raw_executables(self):
        _run_lua(
            '''
import = function() end
dofile(arg[1])

local present, moved, commands = {}, {}, {}
pkginfo = {
    install_file = function() return "/cache/code2prompt-x86_64-unknown-linux-gnu" end,
    install_dir = function() return "/pkg/linux" end,
}
fs = { mkdir_p = function(dir) assert(dir == "/pkg/linux" or dir == "C:/pkg/windows") end }
os.isfile = function(file) return present[file] == true end
os.tryrm = function() end
os.mv = function(source, target)
    table.insert(moved, { source, target })
    present[target] = true
    present[source] = nil
end
system = { exec = function(command) table.insert(commands, command) end }

present["/cache/code2prompt-x86_64-unknown-linux-gnu"] = true
assert(not installed())
assert(install())
assert(#moved == 1 and moved[1][1] == "/cache/code2prompt-x86_64-unknown-linux-gnu")
assert(moved[1][2] == "/pkg/linux/code2prompt")
assert(#commands == 1 and commands[1]:find("chmod +x", 1, true))
assert(installed())

pkginfo.install_file = function() return "C:\\\\cache\\\\code2prompt-x86_64-pc-windows-msvc.exe" end
pkginfo.install_dir = function() return "C:/pkg/windows" end
present["C:\\\\cache\\\\code2prompt-x86_64-pc-windows-msvc.exe"] = true
assert(install())
assert(#moved == 2 and moved[2][2] == "C:/pkg/windows/code2prompt.exe")
assert(#commands == 1, "Windows executable must not run chmod")
assert(installed())
''',
            PKG_FILE,
        )

    @pytest.mark.static
    def test_config_registers_and_uninstall_removes_command(self):
        _run_lua(
            '''
import = function() end
dofile(arg[1])
local added, removed = {}, {}
pkginfo = { install_dir = function() return "/pkg/code2prompt/4.2.0" end }
xvm = {
    add = function(name, options) table.insert(added, { name, options }) end,
    remove = function(name) table.insert(removed, name) end,
}
assert(config())
assert(#added == 1 and added[1][1] == "code2prompt")
assert(added[1][2].bindir == "/pkg/code2prompt/4.2.0")
assert(uninstall())
assert(#removed == 1 and removed[1] == "code2prompt")
''',
            PKG_FILE,
        )

    @pytest.mark.static
    def test_no_typos(self):
        assert_no_typos(PKG_FILE)


class TestIndex:
    @pytest.mark.index
    def test_xim_add(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestIsolation:
    @pytest.mark.isolation
    def test_no_exec_xvm(self):
        assert_no_exec_xvm(PKG_FILE)

    @pytest.mark.isolation
    def test_no_bashrc_modification(self):
        assert_no_bashrc_modification(PKG_FILE)

    @pytest.mark.isolation
    def test_no_direct_path_modification(self):
        assert_no_direct_path_modification(PKG_FILE)

    @pytest.mark.isolation
    def test_new_api_only(self):
        assert_uses_new_api(PKG_FILE)

    @pytest.mark.isolation
    def test_no_direct_package_manager(self):
        assert_no_direct_pkg_manager(PKG_FILE)

    @pytest.mark.isolation
    def test_portable_lua_and_libxpkg_only(self):
        source = Path(PKG_FILE).read_text(encoding="utf-8")
        assert set(re.findall(r'import\("([^"]+)"\)', source)) <= {
            "xim.libxpkg.fs",
            "xim.libxpkg.pkginfo",
            "xim.libxpkg.system",
            "xim.libxpkg.xvm",
        }
        assert not re.search(r"\b(?:path\.|is_host\(|os\.host\(|raise\()", source)


_LINUX_X86_64 = pytest.mark.skipif(
    current_platform() != "linux" or current_arch() != "x86_64",
    reason="the upstream release only supplies a Linux x86_64 binary",
)


class TestLifecycle:
    @pytest.mark.lifecycle
    @_LINUX_X86_64
    def test_install(self):
        assert_install_succeeds(under_test(PKG), timeout=180)


class TestVerify:
    @pytest.mark.verify
    @_LINUX_X86_64
    def test_help(self):
        assert_command_output("code2prompt --help", contains="code2prompt")

    @pytest.mark.verify
    @_LINUX_X86_64
    def test_registered(self):
        assert_xvm_registered(PKG)
        assert_xvm_shim_exists(PKG)
        shim = Path(subos_bin_dir()) / PKG
        assert shim.is_file(), f"xvm shim is not a file: {shim}"
        assert os.access(shim, os.X_OK), f"xvm shim is not executable: {shim}"
