"""Verified official diskonaut musl archive and isolated lifecycle coverage."""
from pathlib import Path
import platform
import re
import shutil
import subprocess
import sys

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
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "diskonaut"
PKG_FILE = "pkgs/d/diskonaut.lua"
ROOT = Path(__file__).resolve().parents[2]
SUPPORTED = sys.platform == "linux" and platform.machine().lower() in {"x86_64", "amd64"}


def run_lua(source):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    assert lua, "Lua is required to validate recipe resources and hooks"
    return subprocess.run([lua, "-", PKG_FILE], input=source, cwd=ROOT,
                          capture_output=True, text=True, check=True, timeout=15)


def run_xlings(*args):
    binary = Path(xlings_home()) / "bin" / "xlings"
    command = str(binary) if binary.is_file() else shutil.which("xlings")
    assert command, "xlings is required for lifecycle tests"
    result = subprocess.run([command, *args], capture_output=True, text=True, timeout=180)
    output = result.stdout + result.stderr
    assert result.returncode == 0 and "[error]" not in output.lower(), output
    return output


def executable():
    subos = Path(xlings_home()) / "subos"
    for name in ("current", "default"):
        candidate = subos / name / "bin" / PKG
        if candidate.is_file():
            return str(candidate)
    pytest.fail("Missing installed diskonaut shim")


class TestStatic:
    @pytest.mark.static
    def test_metadata(self):
        meta = parse_xpkg(PKG_FILE)
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_no_typos(PKG_FILE)
        assert_valid_xvm_node_kinds(meta)
        assert_config_registers_package_name(meta)
        assert set(meta.platforms) == {"linux"}
        assert meta.programs == [PKG]

    @pytest.mark.static
    def test_official_resource_and_updater(self):
        run_lua('''
function import() end
assert(loadfile(arg[1]))()
assert(package.spec == "2" and package.name == "diskonaut")
assert(package.licenses[1] == "MIT" and package.xvm_enable == true)
assert(#package.archs == 1 and package.archs[1] == "x86_64")
assert(package.xpm.linux.latest.ref == "0.11.0")
local hashes = package.xpm.linux["0.11.0"].sha256
assert(hashes.x86_64 == "ec4f0103b5e507e15752bb1958644bc168d6ad277c59dd12a771fb28178bf725")
local count = 0
for _ in pairs(hashes) do count = count + 1 end
assert(count == 1 and package.xpm.linux.deps == nil)
local url = "https://github.com/imsnif/diskonaut/releases/download/0.11.0/diskonaut-0.11.0-unknown-linux-musl.tar.gz"
assert(package.xpm.source:gsub("%${version}", "0.11.0") == url)
local auto = package.extensions.autoupdate
assert(auto.source == "https://github.com/imsnif/diskonaut/releases")
assert(auto.resources.CN == nil and auto.resources.GLOBAL.required == true)
assert(auto.resources.GLOBAL.url.linux.x86_64:gsub("%${tag}", "0.11.0"):gsub("%${version}", "0.11.0") == url)
assert(auto.resources.GLOBAL.url.linux.aarch64 == nil)
assert(auto.resources.GLOBAL.url.windows == nil and auto.resources.GLOBAL.url.macosx == nil)
''')

    @pytest.mark.static
    def test_hooks_require_payload_and_preserve_isolation(self):
        run_lua('''
function import() end
local files = { ["/cache/diskonaut.tar.gz"] = true }
local commands, registrations, removals = {}, {}, {}
pkginfo = {
    install_file = function() return "/cache/diskonaut.tar.gz" end,
    name = function() return "diskonaut" end,
    install_dir = function() return "/packages/diskonaut/0.11.0" end,
}
os.isfile = function(path) return files[path] == true end
os.tryrm = function(path) files[path .. "/diskonaut"] = nil end
fs = { mkdir_p = function(path) assert(path == pkginfo.install_dir()) end }
system = { exec = function(command)
    table.insert(commands, command)
    files[pkginfo.install_dir() .. "/diskonaut"] = true
end }
payload = assert(loadfile("libs/payload.lua"))()
xvm = {
    add = function(name, options) registrations[name] = options.bindir end,
    remove = function(name) table.insert(removals, name) end,
}
assert(loadfile(arg[1]))()
assert(not installed())
assert(install() and installed())
assert(#commands == 1 and commands[1] == 'tar -xzf "/cache/diskonaut.tar.gz" -C "/packages/diskonaut/0.11.0"')
assert(config() and registrations.diskonaut == pkginfo.install_dir())
assert(uninstall() and #removals == 1 and removals[1] == "diskonaut")
-- A successful extraction command with missing payload must still fail.
system.exec = function() end
local ok, err = pcall(install)
assert(not ok and tostring(err):find("diskonaut", 1, true))
files["/cache/diskonaut.tar.gz"] = nil
ok, err = pcall(install)
assert(not ok and tostring(err):find("archive not found", 1, true))
''')


class TestIsolation:
    @pytest.mark.isolation
    def test_subos_compliance(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        source = (ROOT / PKG_FILE).read_text()
        assert set(re.findall(r'import\("([^"]+)"\)', source)) == {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.system",
            "xim.libxpkg.xvm", "xim.pkgindex.payload",
        }
        assert not re.search(r'\b(?:path\.|os\.(?:host|curdir|execv)\(|is_host\(|raise\()', source)


@pytest.mark.skipif(not SUPPORTED, reason="Official binary supports Linux x86-64 only")
class TestIndex:
    @pytest.mark.index
    def test_register_and_search(self):
        assert_xim_add_succeeds(PKG_FILE)
        assert PKG in run_xlings("search", under_test(PKG), "--agent")


@pytest.mark.skipif(not SUPPORTED, reason="Official binary supports Linux x86-64 only")
class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        run_xlings("install", under_test(PKG), "--yes", "--agent")
        assert Path(executable()).is_file()


@pytest.mark.skipif(not SUPPORTED, reason="Official binary supports Linux x86-64 only")
class TestVerify:
    @pytest.mark.verify
    def test_version(self):
        result = subprocess.run([executable(), "--version"], capture_output=True,
                                text=True, check=True, timeout=10)
        assert result.stdout.strip() == "diskonaut 0.11.0"

    @pytest.mark.verify
    def test_help(self):
        result = subprocess.run([executable(), "--help"], capture_output=True,
                                text=True, check=True, timeout=10)
        assert "The folder to scan" in result.stdout
        assert "--apparent-size" in result.stdout
