"""Tests for the ClickHouse CLI package."""
import shutil
import subprocess
from pathlib import Path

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
    assert_xim_add_succeeds,
)
from tests.lib.xpkg_parser import parse_xpkg

PKG = "clickhouse"
PKG_FILE = "pkgs/c/clickhouse.lua"
REPO_ROOT = Path(__file__).resolve().parents[2]


def _run_lua(script):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter is unavailable")
    return subprocess.run(
        [lua, "-", PKG_FILE],
        input=script,
        text=True,
        capture_output=True,
        check=True,
        cwd=REPO_ROOT,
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
        assert meta.spec == "2"
        assert_valid_type(meta)

    @pytest.mark.static
    def test_no_typos(self):
        assert_no_typos(PKG_FILE)

    @pytest.mark.static
    def test_xvm_registration(self, meta):
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)

    @pytest.mark.static
    def test_linux_client_resources_and_hooks(self):
        _run_lua('''
import = function() end
dofile(arg[1])

assert(package.name == "clickhouse")
assert(package.programs and #package.programs == 1 and package.programs[1] == "clickhouse")
assert(package.archs[1] == "x86_64" and package.archs[2] == "aarch64")
assert(package.xpm.linux and not package.xpm.macosx and not package.xpm.windows)
local platform = package.xpm.linux
assert(platform.latest.ref == "26.9.43.13")
assert(platform.source.GLOBAL == "https://github.com/ClickHouse/ClickHouse/releases/download/v${version}-stable/clickhouse-common-static-${version}-${arch_alias}.tgz")
local release = platform[platform.latest.ref]
assert(release.arch_alias.x86_64 == "amd64" and release.arch_alias.aarch64 == "arm64")
assert(release.sha256.x86_64 == "61a65c645944c110fd8f1835131f3111fadd035926e79a89bc1df672c37805ac")
assert(release.sha256.aarch64 == "a57887adcfcda9787e3989efeb5217b0c2c1f3b08ca432a11869fd077dba67dc")
assert(package.extensions == nil, "do not opt into unverified autoupdate")
''')

    @pytest.mark.static
    def test_hooks_install_only_common_static_executable(self):
        _run_lua('''
local files, removed, moved, commands, registrations = {}, {}, {}, {}, {}
local archive = "/cache/clickhouse-common-static-26.9.43.13-amd64.tgz"
local install_dir = "/xpkgs/clickhouse/26.9.43.13"
pkginfo = {
    version = function() return "26.9.43.13" end,
    install_file = function() return archive end,
    install_dir = function() return install_dir end,
}
fs = { mkdir_p = function() end }
system = { exec = function(cmd)
    commands[#commands + 1] = cmd
    if cmd:find("^tar ") then files[install_dir .. ".unpack/clickhouse-common-static-26.9.43.13/usr/bin/clickhouse"] = true end
end }
xvm = {
    add = function(name, opts) registrations[#registrations + 1] = {"add", name, opts} end,
    remove = function(name) registrations[#registrations + 1] = {"remove", name} end,
}
os.isfile = function(p) return files[p] == true end
os.tryrm = function(p) removed[#removed + 1] = p end
os.mv = function(src, dst)
    moved[#moved + 1] = {src, dst}
    files[src] = nil
    files[dst] = true
end

import = function() end
dofile(arg[1])
assert(not installed())
files[archive] = true
assert(install())
assert(installed())
assert(#commands == 2)
assert(commands[1] == 'tar -xzf "' .. archive .. '" -C "' .. install_dir .. '.unpack"')
assert(commands[2] == 'chmod +x "' .. install_dir .. '/clickhouse"')
assert(#moved == 1 and moved[1][2] == install_dir .. "/clickhouse", "only the real executable is of the payload")
assert(removed[#removed] == install_dir .. ".unpack")
assert(config())
assert(#registrations == 1 and registrations[1][1] == "add")
assert(registrations[1][2] == "clickhouse" and registrations[1][3].bindir == install_dir)
assert(uninstall())
assert(#registrations == 2 and registrations[2][1] == "remove" and registrations[2][2] == "clickhouse")

-- When the installer already unpacked the archive, move just its executable.
files, moved, commands = {}, {}, {}
local extracted = "/cache/clickhouse-common-static-26.9.43.13/usr/bin/clickhouse"
files[extracted] = true
assert(install())
assert(#moved == 1 and moved[1][1] == extracted and moved[1][2] == install_dir .. "/clickhouse")
assert(#commands == 1 and commands[1] == 'chmod +x "' .. install_dir .. '/clickhouse"')
assert(removed[#removed] == "/cache/clickhouse-common-static-26.9.43.13")
''')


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
    def test_no_direct_package_manager(self):
        assert_no_direct_pkg_manager(PKG_FILE)

    @pytest.mark.isolation
    def test_new_api(self):
        assert_uses_new_api(PKG_FILE)
