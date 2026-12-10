"""Verify gh-dash release resources, dependency declarations, and isolated CLI behavior."""
from contextlib import nullcontext
import os
import shutil
import subprocess
import sys
from pathlib import Path

import pytest

from tests.lib.assertions import (
    assert_no_bashrc_modification,
    assert_no_direct_path_modification,
    assert_no_direct_pkg_manager,
    assert_no_exec_xvm,
    assert_required_fields,
    assert_uses_new_api,
    assert_valid_spec,
    assert_valid_type,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

ROOT = Path(__file__).resolve().parents[2]
PKG = "gh-dash"
PKG_FILE = "pkgs/g/gh-dash.lua"
VERSION = "4.26.3"
SUPPORTED = pytest.mark.skipif(
    sys.platform not in ("linux", "win32"),
    reason="The index has no managed macOS Git dependency",
)


def run_command(args, **kwargs):
    # Lip Gloss queries the Windows console during package initialization,
    # before Cobra parses even --version; a redirected stdin breaks cancellation.
    console_input = os.name == "nt" and "input" not in kwargs
    with open("CONIN$", "r") if console_input else nullcontext(None) as stdin:
        result = subprocess.run(args, stdin=stdin, text=True, capture_output=True, timeout=180, **kwargs)
    assert result.returncode == 0, result.stdout + result.stderr
    assert "[error]" not in result.stderr.lower(), result.stderr
    return result.stdout


def xlings(*args):
    suffix = ".exe" if os.name == "nt" else ""
    binary = Path(xlings_home()) / "bin" / ("xlings" + suffix)
    return run_command([str(binary), *args], cwd=ROOT)


def gh_dash_binary():
    suffix = ".exe" if os.name == "nt" else ""
    for subos in (os.environ.get("XLINGS_TEST_SUBOS", "current"), "default"):
        binary = Path(xlings_home()) / "subos" / subos / "bin" / ("gh-dash" + suffix)
        if binary.is_file():
            return str(binary)
    pytest.fail("The isolated gh-dash shim is missing")


class TestStatic:
    @pytest.mark.static
    def test_metadata(self):
        meta = parse_xpkg(PKG_FILE)
        for check in (assert_required_fields, assert_valid_spec, assert_valid_type):
            check(meta)
        assert meta.name == PKG

    @pytest.mark.static
    def test_release_matrix_and_runtime_dependencies(self):
        script = r'''
import = function() end
dofile(arg[1])
assert(package.xpm.macosx == nil)
assert(#package.archs == 1 and package.archs[1] == "x86_64")
local expected = {
    linux = {
        source = "linux-${arch_alias}",
        hashes = {
            x86_64 = "9178abe35621ebe0d03978db0601c1f1aa9e7d42437bf71a07b6f6e43a7e7b40",
        },
    },
    windows = {
        source = "windows-${arch_alias}.exe",
        hashes = {
            x86_64 = "972d49d0dddc2b47cb6d81f0e0a18638a4753776d38d130b13b1d0026f65ac3c",
        },
    },
}
for platform, expected_platform in pairs(expected) do
    local entry = package.xpm[platform]
    assert(entry.latest.ref == "4.26.3")
    assert(entry.deps.runtime[1] == "xim:github-gh")
    assert(entry.deps.runtime[2] == "xim:git")
    local version = entry[entry.latest.ref]
    for arch, hash in pairs(expected_platform.hashes) do
        assert(version.sha256[arch] == hash)
        assert(#hash == 64 and hash:match("^%x+$"))
        local alias = version.arch_alias[arch]
        assert(alias == "amd64")
        local expected_url = "https://github.com/dlvhdr/gh-dash/releases/download/v4.26.3/gh-dash_v4.26.3_" .. expected_platform.source:gsub("%${arch_alias}", alias)
        local actual_url = entry.source:gsub("%${version}", "4.26.3"):gsub("%${arch_alias}", alias)
        assert(actual_url == expected_url, actual_url)
    end
end
'''
        run_command([shutil.which("lua5.4") or "lua", "-", PKG_FILE], input=script, cwd=ROOT)

    @pytest.mark.static
    def test_hooks_keep_standalone_payload_boundaries(self):
        script = r'''
import = function() end
dofile(arg[1])
local dir, source = "/isolated/payload", "/download/gh-dash_linux-amd64"
local files, commands, registrations, removals = {}, {}, {}, {}
pkginfo = { install_dir = function() return dir end, install_file = function() return source end }
fs = { mkdir_p = function(path) assert(path == dir) end }
system = { exec = function(command) table.insert(commands, command) end }
xvm = {
    add = function(name, options) registrations[name] = options end,
    remove = function(name) table.insert(removals, name) end,
}
os = {
    isfile = function(path) return files[path] == true end,
    mv = function(old, new)
        assert(old == source)
        assert(new == dir .. "/gh-dash" or new == dir .. "/gh-dash.exe")
        files[new] = true
    end,
}
assert(not installed())
assert(install() and installed())
assert(commands[1] == 'chmod +x "' .. dir .. '/gh-dash"')
files, commands = {}, {}
source = "/download/gh-dash_windows-amd64.exe"
assert(install() and installed())
assert(files[dir .. "/gh-dash.exe"] and #commands == 0)
assert(config())
assert(registrations["gh-dash"].bindir == dir and registrations.gh == nil)
assert(uninstall() and #removals == 1 and removals[1] == "gh-dash")
files = {}
os.mv = function() end
local ok, reason = pcall(install)
assert(not ok and reason:match("executable missing"))
'''
        run_command([shutil.which("lua5.4") or "lua", "-", PKG_FILE], input=script, cwd=ROOT)


class TestIsolation:
    @pytest.mark.isolation
    def test_hooks_do_not_modify_host_environment(self):
        for check in (
            assert_no_exec_xvm,
            assert_no_bashrc_modification,
            assert_no_direct_path_modification,
            assert_no_direct_pkg_manager,
            assert_uses_new_api,
        ):
            check(PKG_FILE)


class TestIndex:
    @pytest.mark.index
    def test_register(self):
        xlings("config", "--add-xpkg", str(ROOT / PKG_FILE))


@SUPPORTED
class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        xlings("install", under_test(PKG), "-y")
        assert Path(gh_dash_binary()).is_file()


@SUPPORTED
class TestVerify:
    @pytest.mark.verify
    def test_version(self):
        assert VERSION in run_command([gh_dash_binary(), "--version"])

    @pytest.mark.verify
    def test_help_without_github_credentials(self):
        output = run_command([gh_dash_binary(), "--help"])
        assert "GitHub" in output
        assert "USAGE" in output
