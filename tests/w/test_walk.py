"""Tests for the walk terminal file manager package."""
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
    assert_no_exec_xvm,
    assert_no_direct_pkg_manager,
    assert_required_fields,
    assert_uses_new_api,
    assert_valid_spec,
    assert_valid_type,
    assert_valid_xvm_node_kinds,
    assert_xim_add_succeeds,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "walk"
PKG_FILE = "pkgs/w/walk.lua"
VERSION = "1.14.0"
REPO_ROOT = Path(__file__).resolve().parents[2]


def _shim():
    suffix = ".exe" if os.name == "nt" else ""
    subos = os.environ.get("XLINGS_TEST_SUBOS", "current")
    root = Path(xlings_home()) / "subos"
    candidates = [root / subos / "bin" / (PKG + suffix),
                  root / "default" / "bin" / (PKG + suffix)]
    shim = next((path for path in candidates if path.is_file()), None)
    assert shim, f"walk shim missing: {candidates}"
    return shim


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
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)

    @pytest.mark.static
    def test_platform_architecture_hashes_and_updater_urls(self):
        lua = shutil.which("lua5.4") or shutil.which("lua")
        assert lua, "Lua is required to evaluate the resource matrix"
        source = r'''
function import() end
assert(loadfile(arg[1]))()
local expected = {
    linux = { x86_64 = "amd64", aarch64 = "arm64", prefix = "walk_linux_" },
    macosx = { x86_64 = "amd64", aarch64 = "arm64", prefix = "walk_darwin_" },
    windows = { x86_64 = "amd64", aarch64 = "arm64", prefix = "walk_windows_" },
}
assert(package.spec == "2")
assert(package.licenses[1] == "MIT")
assert(package.ci.mirror == true)
assert(package.programs[1] == "walk" and package.xvm_enable)
local auto = assert(package.extensions.autoupdate)
assert(auto.source == package.repo .. "/releases")
assert(auto.resources.GLOBAL.required == true)
assert(auto.resources.CN == nil)
for platform, arches in pairs(expected) do
    local p = assert(package.xpm[platform])
    assert(p.latest.ref == "1.14.0")
    local entry = assert(p["1.14.0"])
    for _, arch in ipairs({"x86_64", "aarch64"}) do
        local alias = arches[arch]
        assert(entry.arch_alias[arch] == alias, platform .. "/" .. arch)
        local hash = assert(entry.sha256[arch], platform .. "/" .. arch)
        assert(#hash == 64 and hash:match("^[0-9a-f]+$"), platform .. "/" .. arch)
        local resolved = p.source:gsub("%${version}", "1.14.0")
            :gsub("%${arch_alias}", alias)
        local update = assert(auto.resources.GLOBAL.url[platform][arch])
            :gsub("%${tag}", "v1.14.0"):gsub("%${version}", "1.14.0")
        assert(resolved == update, platform .. "/" .. arch .. " URL mismatch")
        assert(resolved:match("/" .. arches.prefix .. alias .. "%.exe?$") or
            resolved:match("/" .. arches.prefix .. alias .. "$"), resolved)
    end
    for arch in pairs(entry.sha256) do
        assert(arch == "x86_64" or arch == "aarch64", "unexpected arch " .. arch)
    end
end
'''
        subprocess.run(
            [lua, "-", PKG_FILE], input=source, text=True, check=True,
            cwd=REPO_ROOT, capture_output=True, timeout=15,
        )

    @pytest.mark.static
    def test_raw_binary_install_hooks_in_lua_sandbox(self):
        lua = shutil.which("lua5.4") or shutil.which("lua")
        assert lua, "Lua is required to exercise recipe hooks"
        source = r'''
local files, execs, xvm_calls = {}, {}, {}
local cur_install_file, cur_install_dir = "", ""
local mods = {
    ["xim.libxpkg.pkginfo"] = function()
        pkginfo = {
            install_file = function() return cur_install_file end,
            install_dir = function() return cur_install_dir end,
        }
    end,
    ["xim.libxpkg.fs"] = function() end,
    ["xim.libxpkg.system"] = function()
        system = { exec = function(cmd) table.insert(execs, cmd) end }
    end,
    ["xim.libxpkg.xvm"] = function()
        xvm = {
            add = function(name, opts) table.insert(xvm_calls, {"add", name, opts}) end,
            remove = function(name) table.insert(xvm_calls, {"remove", name}) end,
        }
    end,
}
function import(name) assert(mods[name], "unexpected import: " .. name)() end
os.isfile = function(path) return files[path] == true end
os.tryrm = function(dir)
    for path in pairs(files) do
        if path:sub(1, #dir) == dir then files[path] = nil end
    end
end
os.mkdir = function() end
os.mv = function(src, dst)
    assert(files[src], "missing input " .. src)
    files[src] = nil
    files[dst] = true
end
assert(loadfile(arg[1]))()

cur_install_file = "/tmp/walk_linux_amd64"
cur_install_dir = "/store/xpkgs/xim-x-walk/1.14.0"
files[cur_install_file] = true
assert(not installed())
assert(install())
assert(files[cur_install_dir .. "/walk"])
assert(#execs == 1 and execs[1]:match("chmod %+x"))
assert(installed())

files, execs = {}, {}
cur_install_file = "C:\\download\\walk_windows_amd64.exe"
cur_install_dir = "C:\\store\\xpkgs\\xim-x-walk\\1.14.0"
files[cur_install_file] = true
assert(not installed())
assert(install())
assert(files[cur_install_dir .. "/walk.exe"])
assert(#execs == 0, "Windows payload must not run chmod")
assert(installed())

assert(config())
assert(xvm_calls[1][1] == "add" and xvm_calls[1][2] == "walk")
assert(xvm_calls[1][3].bindir == cur_install_dir)
assert(uninstall())
assert(xvm_calls[2][1] == "remove" and xvm_calls[2][2] == "walk")
'''
        subprocess.run(
            [lua, "-", PKG_FILE], input=source, text=True, check=True,
            cwd=REPO_ROOT, capture_output=True, timeout=15,
        )

    @pytest.mark.static
    def test_known_typo_free(self):
        from tests.lib.assertions import assert_no_typos
        assert_no_typos(PKG_FILE)


class TestIsolation:
    @pytest.mark.isolation
    def test_no_direct_xvm_execution(self):
        assert_no_exec_xvm(PKG_FILE)

    @pytest.mark.isolation
    def test_no_shell_profile_or_path_changes(self):
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)

    @pytest.mark.isolation
    def test_only_portable_libxpkg_imports(self, meta):
        assert_uses_new_api(PKG_FILE)
        assert set(meta.imports) <= {
            "xim.libxpkg.pkginfo", "xim.libxpkg.fs", "xim.libxpkg.xvm",
        }
        assert not re.search(r"\b(?:path\.|is_host\(|os\.(?:host|arch|curdir|execv)\(|raise\()",
                             meta.raw_content)
        assert_no_direct_pkg_manager(PKG_FILE)


class TestIndex:
    @pytest.mark.index
    def test_xim_add(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        from tests.lib.assertions import assert_install_succeeds
        assert_install_succeeds(under_test(PKG))


class TestVerify:
    @pytest.mark.verify
    def test_version_via_xvm(self):
        result = subprocess.run([str(_shim()), "--version"], capture_output=True,
                                text=True, check=True, timeout=15)
        assert os.environ.get("XLINGS_TEST_VERSION", VERSION) in result.stdout

    @pytest.mark.verify
    def test_installed_payload_exists(self):
        version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        roots = list((Path(xlings_home()) / "data" / "xpkgs").glob(f"*-x-walk/{version}"))
        exe = "walk.exe" if os.name == "nt" else "walk"
        assert any((root / exe).is_file() for root in roots), f"walk executable missing: {roots}"


    @pytest.mark.verify
    def test_help_documents_terminal_navigation(self):
        # Upstream intentionally exits 1 after printing --help; no TTY is needed.
        proc = subprocess.run([str(_shim()), "--help"], capture_output=True,
                              text=True, timeout=15)
        output = proc.stdout + proc.stderr
        assert "Usage: walk [path]" in output
        assert "ctrl+c" in output.lower()
