"""Tests for the official Grafana Loki server package."""
from pathlib import Path
import shutil
import subprocess

import pytest

from tests.lib.assertions import (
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
    assert_xim_add_succeeds,
    assert_command_output,
)
from tests.lib.platform_utils import skip_if_not, under_test
from tests.lib.xpkg_parser import parse_xpkg

PKG = "loki"
PKG_FILE = "pkgs/l/loki.lua"
VERSION = "3.7.11"
REPO = Path(__file__).resolve().parents[2]


def _run_lua(script, *args):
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
    def test_valid_spec_and_type(self, meta):
        assert_valid_spec(meta)
        assert_valid_type(meta)

    @pytest.mark.static
    def test_no_typos(self):
        assert_no_typos(PKG_FILE)

    @pytest.mark.static
    def test_package_registration(self, meta):
        assert_config_registers_package_name(meta)

    @pytest.mark.static
    def test_stable_release_resources_match_official_manifest(self):
        _run_lua('''
import = function() end
assert(loadfile(arg[1]))()
assert(package.name == "loki")
assert(package.programs[1] == "loki" and #package.programs == 1)
assert(package.xvm_enable == true)
assert(package.archs[1] == "x86_64" and package.archs[2] == "aarch64")

local expected = {
    linux = {
        source = "https://github.com/grafana/loki/releases/download/v${version}/loki-linux-${arch_alias}.zip",
        assets = {
            x86_64 = { alias = "amd64", hash = "85063c20203a7c1f24c2eaab3b057ae088a849118a1ee7828351785ce195af79" },
            aarch64 = { alias = "arm64", hash = "d298898ecc1452337db75a5eef71250a541d1d18b8277730ce5987920ec8d1e3" },
        },
    },
    macosx = {
        source = "https://github.com/grafana/loki/releases/download/v${version}/loki-darwin-${arch_alias}.zip",
        assets = {
            x86_64 = { alias = "amd64", hash = "4325b0fad6d0421346bc07b438808e2e1000da6ed2b1407dd7f64b06f97ca0e7" },
            aarch64 = { alias = "arm64", hash = "2d5330e71528e27b05e455f1436692f1619cffd5e66945c02c8c4a6c2e9b7c41" },
        },
    },
    windows = {
        source = "https://github.com/grafana/loki/releases/download/v${version}/loki-windows-${arch_alias}.exe.zip",
        assets = {
            x86_64 = { alias = "amd64", hash = "25614f6ac51ffc596a699a77a37ebf6a814587565ea23eb2d4c49e3b7a71efbb" },
        },
    },
}

for platform, spec in pairs(expected) do
    local entry = assert(package.xpm[platform], "missing platform " .. platform)
    assert(entry.source == spec.source, "wrong asset source for " .. platform)
    assert(entry.latest.ref == "3.7.11", "latest must point to the stable release")
    local release = assert(entry[entry.latest.ref])
    for arch, asset in pairs(spec.assets) do
        assert(release.arch_alias[arch] == asset.alias, "wrong asset architecture " .. platform .. "/" .. arch)
        assert(release.sha256[arch] == asset.hash, "wrong release SHA256 " .. platform .. "/" .. arch)
        assert(#release.sha256[arch] == 64 and release.sha256[arch]:match("^%x+$"))
        local url = entry.source:gsub("%${version}", "3.7.11"):gsub("%${arch_alias}", asset.alias)
        local os_name = platform == "macosx" and "darwin" or platform
        local expected_asset = platform == "windows"
            and "loki-windows-" .. asset.alias .. ".exe.zip"
            or "loki-" .. os_name .. "-" .. asset.alias .. ".zip"
        assert(url == "https://github.com/grafana/loki/releases/download/v3.7.11/" .. expected_asset,
               "wrong resolved release URL " .. platform .. "/" .. arch)
    end
    for arch in pairs(release.sha256) do
        assert(spec.assets[arch], "unexpected architecture " .. platform .. "/" .. arch)
    end
end
''', PKG_FILE)

    @pytest.mark.static
    def test_install_renames_server_binary_and_never_starts_service(self):
        _run_lua('''
import = function() end
assert(loadfile(arg[1]))()

local files, commands, moves, added, removed = {}, {}, {}, {}, {}
local archive, install_dir
pkginfo = {
    name = function() return "loki" end,
    version = function() return "3.7.11" end,
    install_file = function() return archive end,
    install_dir = function() return install_dir end,
}
os.isfile = function(file) return files[file] == true end
os.tryrm = function(dir)
    for file in pairs(files) do
        if file == dir or file:sub(1, #dir + 1) == dir .. "/" then files[file] = nil end
    end
end
os.mv = function(src, dst)
    assert(files[src], "missing binary to rename: " .. src)
    files[src] = nil
    files[dst] = true
    moves[#moves + 1] = {src, dst}
end
fs = { mkdir_p = function() end }
system = {
    exec = function(command)
        commands[#commands + 1] = command
        if command:match("^unzip ") then
            local name = archive:gsub("\\\\", "/"):match("([^/]+)%.zip$")
            files[install_dir .. "/" .. name] = true
        elseif command:match("^chmod ") then
            assert(files[install_dir .. "/loki"], "chmod must target the renamed Loki server")
        else
            error("unexpected command; install must not start a service: " .. command)
        end
    end,
}
payload = {
    unpack = function(options)
        assert(next(options) == nil, "Windows ZIP must be extracted without strip")
        local name = archive:gsub("\\\\", "/"):match("([^/]+)%.zip$")
        files[install_dir .. "/" .. name] = true
    end,
    require = function(names)
        assert(#names == 1 and files[install_dir .. "/" .. names[1]])
        return true
    end,
    present = function(names)
        return #names == 1 and files[install_dir .. "/" .. names[1]] == true
    end,
}
xvm = {
    add = function(name) added[#added + 1] = name end,
    remove = function(name) removed[#removed + 1] = name end,
}

archive, install_dir = "/cache/loki-linux-amd64.zip", "/xpkgs/loki/3.7.11"
assert(not installed())
assert(install())
assert(installed())
assert(files[install_dir .. "/loki"])
assert(#commands == 2 and commands[1]:match("^unzip ") and commands[2]:match("^chmod "))
assert(#moves == 1 and moves[1][1] == install_dir .. "/loki-linux-amd64")
assert(moves[1][2] == install_dir .. "/loki")

archive, install_dir = "C:/cache/loki-windows-amd64.exe.zip", "C:/xpkgs/loki/3.7.11"
assert(not installed())
assert(install())
assert(installed())
assert(files[install_dir .. "/loki.exe"])
assert(#commands == 2, "Windows install must not run an external service command")
assert(#moves == 2 and moves[2][1] == install_dir .. "/loki-windows-amd64.exe")
assert(moves[2][2] == install_dir .. "/loki.exe")
assert(config() and added[1] == "loki")
assert(uninstall() and removed[1] == "loki")
''', PKG_FILE)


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
    def test_no_host_package_manager(self):
        assert_no_direct_pkg_manager(PKG_FILE)

    @pytest.mark.isolation
    def test_new_libxpkg_api(self):
        assert_uses_new_api(PKG_FILE)


class TestIndex:
    @pytest.mark.index
    def test_xim_add(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    @skip_if_not("linux")
    def test_install(self):
        assert_install_succeeds(under_test(PKG, VERSION))


class TestVerify:
    @pytest.mark.verify
    @skip_if_not("linux")
    def test_version_without_starting_server(self):
        assert_command_output("loki -version", contains=VERSION)
