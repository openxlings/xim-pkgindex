"""Ory Kratos: complete resource matrix and offline standalone CLI behavior."""
import os
from pathlib import Path
import re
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
    assert_valid_xvm_node_kinds,
    assert_xim_add_succeeds,
    assert_xvm_registered,
)
from tests.lib.platform_utils import under_test
from tests.lib.xpkg_parser import parse_xpkg

PKG = "kratos"
PKG_FILE = "pkgs/k/kratos.lua"
VERSION = "26.2.0"
ROOT = Path(__file__).resolve().parents[2]


def _lua(script):
    lua = shutil.which("lua5.4") or shutil.which("lua5.3") or shutil.which("lua")
    assert lua, "Lua 5.3+ is required to validate the recipe"
    return subprocess.run(
        [lua, "-", PKG_FILE], input=script, cwd=ROOT,
        text=True, capture_output=True, check=True, timeout=10,
    ).stdout


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_metadata(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_no_typos(PKG_FILE)
        assert_valid_xvm_node_kinds(meta)
        assert_config_registers_package_name(meta)
        assert meta.spec == "2"

    @pytest.mark.static
    def test_complete_resources_and_updater_agree(self, meta):
        assert set(meta.platforms) == {"linux", "macosx", "windows"}
        _lua('''
import = function() end
dofile(arg[1])
assert(package.name == "kratos" and package.programs[1] == "kratos")
assert(package.ci.mirror and package.xvm_enable)
assert(#package.archs == 2)
local auto = package.extensions.autoupdate
assert(auto.source == "https://github.com/ory/kratos/releases")
assert(auto.resources.CN == nil and auto.resources.GLOBAL.required)
local platforms = {linux = true, macosx = true, windows = true}
local aliases = {x86_64 = "64bit", aarch64 = "arm64"}
local count = 0
for plat in pairs(platforms) do
    local p = assert(package.xpm[plat])
    assert(p.latest.ref == "26.2.0" and p.deps == nil)
    local v = assert(p["26.2.0"])
    for arch, alias in pairs(aliases) do
        assert(v.arch_alias[arch] == alias)
        local hash = assert(v.sha256[arch])
        assert(#hash == 64 and hash:match("^%x+$"))
        local resolved = p.source:gsub("%${version}", "26.2.0"):gsub("%${arch_alias}", alias)
        local updated = auto.resources.GLOBAL.url[plat][arch]
            :gsub("%${tag}", "v26.2.0"):gsub("%${version}", "26.2.0")
        assert(resolved == updated, "installer/updater mismatch: " .. plat .. "/" .. arch)
        assert(not resolved:find("sqlite", 1, true))
        count = count + 1
    end
    for arch in pairs(v.sha256) do assert(aliases[arch]) end
end
assert(count == 6)
''')

    @pytest.mark.static
    def test_payload_and_registration_hooks(self):
        _lua(r'''
import = function() end
winpath = dofile("libs/winpath.lua")
payload = dofile("libs/payload.lua")
dofile(arg[1])
local files, commands, added, removed = {}, {}, nil, nil
local archive, root, windows, omit_binary
pkginfo = {
    name = function() return "kratos" end,
    install_file = function() return archive end,
    install_dir = function() return root end,
}
log = {info = function() end}
fs = {mkdir_p = function() end}
os.isfile = function(p) return files[p] == true end
os.host = function() return windows and "windows" or "linux" end
os.getenv = function(k) return k == "SystemRoot" and "C:\\Windows" or nil end
os.tryrm = function(p)
    for f in pairs(files) do
        if f:sub(1, #p + 1) == p .. "/" then files[f] = nil end
    end
end
os.mv = function(src, dst) assert(files[src]); files[src] = nil; files[dst] = true end
system = {exec = function(cmd)
    commands[#commands + 1] = cmd
    if cmd:find("tar", 1, true) then
        files[root .. "/LICENSE"] = true
        if not omit_binary then files[root .. (windows and "/kratos.exe" or "/kratos")] = true end
    end
end}
xvm = {
    add = function(name, opt) added = {name, opt.bindir} end,
    remove = function(name) removed = name end,
}
for _, win in ipairs({false, true}) do
    windows = win
    archive = win and "C:/cache/kratos.zip" or "/cache/kratos.tar.gz"
    root = win and "C:/packages/kratos" or "/packages/kratos"
    files, commands = {[archive] = true}, {}
    assert(not installed())
    assert(install() and installed())
    if win then
        assert(#commands == 1)
        assert(commands[1]:find("C:\\Windows\\System32\\tar.exe", 1, true) == 1)
    else
        assert(#commands == 2 and commands[1]:find("tar -xzf", 1, true) == 1)
    end
    assert(config() and added[1] == "kratos" and added[2] == root)
    assert(uninstall() and removed == "kratos")
    files[root .. "/LICENSE"] = nil
    assert(not installed(), "missing license was accepted")
    files = {[archive] = true}
    omit_binary = true
    assert(not pcall(install), "missing executable was accepted")
    omit_binary = false
    local parent = archive:match("^(.*)/[^/]+$")
    local exe = win and "kratos.exe" or "kratos"
    files, commands = {[parent .. "/" .. exe] = true, [parent .. "/LICENSE"] = true}, {}
    assert(install() and installed(), "pre-extracted payload did not install")
    files = {}
    assert(not pcall(install), "empty payload was accepted")
end
''')


class TestIndex:
    @pytest.mark.index
    def test_register(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestIsolation:
    @pytest.mark.isolation
    @pytest.mark.parametrize("check", [
        assert_no_exec_xvm, assert_no_bashrc_modification,
        assert_no_direct_path_modification, assert_no_direct_pkg_manager,
        assert_uses_new_api,
    ])
    def test_isolation(self, check):
        check(PKG_FILE)

    @pytest.mark.isolation
    def test_portable_hooks(self):
        source = (ROOT / PKG_FILE).read_text(encoding="utf-8")
        assert set(re.findall(r'import\("([^"]+)"\)', source)) == {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.system",
            "xim.libxpkg.xvm", "xim.pkgindex.payload",
        }
        assert not re.search(r"\b(?:path\.|os\.(?:host|arch|curdir|exists|execv)\(|raise\(|try\s*\{)", source)
        assert not re.search(r"system\.exec\([^\n]*(?:serve|migrate|systemctl|launchctl)", source)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test(PKG, VERSION))


@pytest.fixture
def cli(tmp_path):
    executable = shutil.which(PKG)
    assert executable, "installed kratos route is missing"
    env = {
        **os.environ, "HOME": str(tmp_path), "USERPROFILE": str(tmp_path),
        "XDG_CONFIG_HOME": str(tmp_path / "config"),
        "XDG_CACHE_HOME": str(tmp_path / "cache"),
    }

    def run(*args):
        result = subprocess.run(
            [executable, *args], cwd=tmp_path, env=env,
            capture_output=True, text=True, timeout=15,
        )
        assert result.returncode == 0, result.stdout + result.stderr
        return result.stdout

    return run


class TestVerify:
    @pytest.mark.verify
    def test_version(self, cli):
        assert VERSION in cli("version")

    @pytest.mark.verify
    def test_format_local_jsonnet(self, cli, tmp_path):
        source = tmp_path / "identity.jsonnet"
        original = '{identity:{traits:{email:"test@example.invalid"}}}'
        source.write_text(original, encoding="utf-8")
        formatted = cli("format", "jsonnet", str(source))
        assert "identity:" in formatted and "traits:" in formatted
        assert "test@example.invalid" in formatted
        assert "\n" in formatted and formatted != original
        assert source.read_text(encoding="utf-8") == original

    @pytest.mark.verify
    def test_completion_stdout(self, cli):
        output = cli("completion", "bash")
        assert "__kratos" in output and "complete" in output

    @pytest.mark.verify
    def test_registered(self):
        assert_xvm_registered(PKG)
