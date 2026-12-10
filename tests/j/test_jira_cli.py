"""Tests for the Jira CLI package."""
import shutil
import subprocess

import pytest

from tests.lib.assertions import (
    assert_install_succeeds,
    assert_no_bashrc_modification,
    assert_no_direct_path_modification,
    assert_no_exec_xvm,
    assert_no_typos,
    assert_required_fields,
    assert_uses_new_api,
    assert_valid_spec,
    assert_valid_type,
    assert_xim_add_succeeds,
)
from tests.lib.platform_utils import skip_if_not
from tests.lib.xpkg_parser import parse_xpkg

PKG = "jira-cli"
PKG_FILE = "pkgs/j/jira-cli.lua"


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


def _run_lua(script, *args):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter is unavailable")
    return subprocess.run(
        [lua, "-", *args], input=script, text=True, capture_output=True, check=True
    ).stdout


class TestStatic:
    @pytest.mark.static
    def test_required_fields(self, meta):
        assert_required_fields(meta)

    @pytest.mark.static
    def test_spec_type_and_typos(self, meta):
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_no_typos(PKG_FILE)

    @pytest.mark.static
    def test_release_matrix_and_installed_payload(self, meta):
        assert set(meta.platforms) == {"linux", "macosx", "windows"}
        _run_lua(
            '''
import = function() end
dofile(arg[1])
local expected = {
    linux = { x86_64 = "jira_1.7.0_linux_x86_64.tar.gz", aarch64 = "jira_1.7.0_linux_arm64.tar.gz" },
    macosx = { x86_64 = "jira_1.7.0_macOS_x86_64.tar.gz", aarch64 = "jira_1.7.0_macOS_arm64.tar.gz" },
    windows = { x86_64 = "jira_1.7.0_windows_x86_64.zip" },
}
for platform, arches in pairs(expected) do
    local p = assert(package.xpm[platform], "missing platform " .. platform)
    local version = assert(p.latest and p.latest.ref, "missing latest ref " .. platform)
    assert(version == "1.7.0", "unexpected release version " .. version)
    local release = assert(p[version], "missing release entry " .. platform)
    for arch, asset in pairs(arches) do
        local item = assert(release[arch], "missing asset " .. platform .. "/" .. arch)
        assert(item.url:match("/" .. asset .. "$"), "unexpected upstream asset for " .. platform .. "/" .. arch)
        assert(item.sha256 and #item.sha256 == 64 and item.sha256:match("^%x+$"), "invalid SHA256 for " .. platform .. "/" .. arch)
    end
    for arch in pairs(release) do assert(arches[arch], "unsupported asset declared: " .. platform .. "/" .. arch) end
end
pkginfo = { install_dir = function() return "/fake/jira" end }
local existing = {}
os.isfile = function(file) return existing[file] == true end
assert(not installed(), "missing payload must not be considered installed")
existing["/fake/jira/bin/jira"] = true
assert(installed(), "Unix binary should satisfy installed()")
existing["/fake/jira/bin/jira"] = nil
existing["/fake/jira/bin/jira.exe"] = true
assert(installed(), "Windows binary should satisfy installed()")
''',
            PKG_FILE,
        )


    @pytest.mark.static
    def test_archive_install_and_routing_contract(self):
        _run_lua(
            '''
import = function() end
dofile(arg[1])
local archive = "jira_1.7.0_linux_x86_64.tar.gz"
pkginfo = { version = function() return "1.7.0" end,
    install_file = function() return archive end, install_dir = function() return "/pkg" end }
local required
payload = { unpack = function(opt)
    assert(opt.strip == nil or opt.strip == 0, "Windows zip already has bin at its root")
    assert(#opt.extracted == 4, "all supported Unix archive roots must be considered")
end, require = function(files) required = files end }
assert(install())
assert(required[1] == "bin/jira", "Unix binary path must be checked")
archive = "jira_1.7.0_windows_x86_64.zip"
assert(install())
assert(required[1] == "bin/jira.exe", "Windows binary path must be checked")
local registered, removed
xvm = { add = function(name, opt) registered = name; assert(opt.bindir == "/pkg/bin") end,
    remove = function(name) removed = name end }
assert(config() and registered == "jira")
assert(uninstall() and removed == "jira")
''', PKG_FILE)


class TestIndex:
    @pytest.mark.index
    def test_xim_add(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestIsolation:
    @pytest.mark.isolation
    def test_no_direct_xvm_exec(self):
        assert_no_exec_xvm(PKG_FILE)

    @pytest.mark.isolation
    def test_no_shell_profile_or_path_edits(self):
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)

    @pytest.mark.isolation
    def test_new_api_only(self):
        assert_uses_new_api(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    @skip_if_not("linux")
    def test_install(self):
        assert_install_succeeds(PKG)

    @pytest.mark.verify
    @skip_if_not("linux")
    def test_offline_cli_help(self):
        result = subprocess.run(["jira", "--help"], text=True, capture_output=True, timeout=10)
        assert result.returncode == 0, result.stdout + result.stderr
        assert "Interactive Jira command line" in result.stdout

    @pytest.mark.verify
    @skip_if_not("linux")
    def test_version(self):
        result = subprocess.run(["jira", "version"], text=True, capture_output=True, timeout=10)
        assert result.returncode == 0, result.stdout + result.stderr
        assert "1.7.0" in result.stdout
