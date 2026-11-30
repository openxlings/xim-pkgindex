"""Lux package metadata, isolation, archive hooks, and offline CLI checks."""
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
)
from tests.lib.platform_utils import under_test
from tests.lib.xpkg_parser import parse_xpkg

PKG_FILE = "pkgs/l/lux.lua"
ROOT = Path(__file__).resolve().parents[2]


def run_lua(script):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua is required for recipe hook checks")
    return subprocess.run(
        [lua, "-", PKG_FILE], input=script, text=True,
        capture_output=True, check=True, cwd=ROOT, timeout=15,
    ).stdout


@pytest.mark.static
def test_metadata():
    meta = parse_xpkg(PKG_FILE)
    assert_required_fields(meta)
    assert_valid_spec(meta)
    assert_valid_type(meta)
    assert_valid_xvm_node_kinds(meta)
    assert_config_registers_package_name(meta)
    assert_no_typos(PKG_FILE)
    assert meta.spec == "2"
    assert meta.name == "lux"
    assert meta.programs == ["lux"]
    assert meta.has_xvm_enable
    assert all((meta.has_installed, meta.has_install, meta.has_config, meta.has_uninstall))


@pytest.mark.static
def test_resource_matrix_and_updater_match():
    run_lua('''
import = function() end
dofile(arg[1])
assert(package.licenses[1] == "MIT")
assert(package.ci == nil, "ci.mirror superseded by explicit CN legs")
for _, p in ipairs({"linux", "macosx", "windows"}) do
    assert(package.xpm[p].source and package.xpm[p].source.CN, "CN leg on " .. p)
end
local expected = {
    linux = {
        x86_64 = "9cb35bb2d6414be130e91e25962bbfdaa1905ddeba40467aa552ad2e04372ee4",
        aarch64 = "479b09290b8ddda43c994ec5685649eb4635f4bd24ff24e494eddaae473879d7",
    },
    macosx = {
        x86_64 = "fdaae939f0f9196626f76bfa4a8e1c7ff5592d2c5b206ddae8d849c09c720614",
        aarch64 = "550433a17a3f4c18329be525828c4707fab4de8f5d4b8a1a711c189fd0798e2f",
    },
    windows = {
        x86_64 = "bc487da29bac7c0d76607b8ebbe5ca43d6d94c927e551165344eeae713b02098",
        aarch64 = "8920adababa3d76448a1fd4a2cbfd45d148a738c5ed1682c015d800e28e0787f",
    },
}
local auto = package.extensions.autoupdate
assert(auto.source == "https://github.com/iawia002/lux/releases")
assert(auto.resources.GLOBAL.required == true)
for platform, hashes in pairs(expected) do
    local p = assert(package.xpm[platform])
    assert(p.latest.ref == "0.24.1")
    local entry = assert(p[p.latest.ref])
    for arch, sha in pairs(hashes) do
        assert(entry.sha256[arch] == sha, platform .. "/" .. arch)
        local alias = arch == "aarch64" and "arm64" or "x86_64"
        assert(entry.arch_alias[arch] == alias)
        local resolved = p.source.GLOBAL:gsub("%${version}", "0.24.1"):gsub("%${arch_alias}", alias)
        local updater = auto.resources.GLOBAL.url[platform][arch]
            :gsub("%${tag}", "v0.24.1"):gsub("%${version}", "0.24.1")
        assert(resolved == updater)
    end
    for arch in pairs(entry.sha256) do assert(hashes[arch]) end
end
''')


@pytest.mark.static
@pytest.mark.parametrize("windows", [False, True])
def test_archive_hooks_require_real_payload(windows):
    run_lua(('local windows = %s\n' % str(windows).lower()) + r'''
import = function() end
winpath = assert(loadfile("libs/winpath.lua"))()
payload = assert(loadfile("libs/payload.lua"))()
dofile(arg[1])
local dir = "/install/lux"
local exe = windows and "lux.exe" or "lux"
local archive = "/cache/lux_0.24.1" .. (windows and ".zip" or ".tar.gz")
local files, commands, registrations, removals = {}, {}, {}, {}
local land = true
pkginfo = {
    install_file = function() return archive end,
    install_dir = function() return dir end,
    name = function() return "lux" end,
}
fs = { mkdir_p = function() end }
log = { info = function() end }
os.host = function() return windows and "windows" or "linux" end
os.getenv = function() return "C:\\Windows" end
os.isfile = function(p) return files[p] == true end
os.isdir = function() return false end
os.tryrm = function() files[dir .. "/" .. exe] = nil end
os.mv = function(src, dst)
    assert(src == "/cache/" .. exe)
    assert(dst == dir .. "/" .. exe)
    files[src], files[dst] = nil, true
end
system = { exec = function(cmd)
    commands[#commands + 1] = cmd
    if land then files[dir .. "/" .. exe] = true end
end }
xvm = {
    add = function(name, opt) registrations[name] = opt.bindir end,
    remove = function(name) removals[name] = true end,
}
assert(not installed())
files[archive] = true
assert(install())
assert(installed())
if windows then
    assert(commands[1]:find("System32\\tar.exe", 1, true))
else
    assert(commands[1]:find("tar -xzf", 1, true))
    assert(commands[2]:find("chmod +x", 1, true))
end
assert(config() and registrations.lux == dir)
assert(uninstall() and removals.lux)
-- A successful extraction command is not proof of payload installation.
land = false
local ok, err = pcall(install)
assert(not ok and tostring(err):find(exe, 1, true))
assert(not installed())
-- Runtimes that pre-extracted and removed the archive retain only our binary.
files[archive], files["/cache/" .. exe] = nil, true
assert(install() and installed())
assert(not pcall(install), "missing archive and binary must fail")
archive = ""
assert(not pcall(install), "empty install_file must fail")
''')


@pytest.mark.isolation
@pytest.mark.parametrize("check", [
    assert_no_exec_xvm, assert_no_bashrc_modification,
    assert_no_direct_path_modification, assert_no_direct_pkg_manager,
    assert_uses_new_api,
])
def test_isolation(check):
    check(PKG_FILE)


@pytest.mark.isolation
def test_portable_imports():
    source = (ROOT / PKG_FILE).read_text(encoding="utf-8")
    assert set(re.findall(r'import\("([^"]+)"\)', source)) == {
        "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.system",
        "xim.libxpkg.xvm", "xim.pkgindex.payload",
    }
    assert not re.search(r'\b(?:path\.|os\.host\(|os\.arch\(|raise\(|is_host\()', source)


@pytest.mark.index
def test_register_in_isolated_index(tmp_path, monkeypatch):
    monkeypatch.setenv("XLINGS_HOME", str(tmp_path / "xlings"))
    assert_xim_add_succeeds(PKG_FILE)


@pytest.mark.lifecycle
def test_install():
    assert_install_succeeds(under_test("lux"))


@pytest.mark.verify
@pytest.mark.parametrize("args, expected_code, expected", [
    (["--version"], 0, os.environ.get("XLINGS_TEST_VERSION", "0.24.1")),
    (["--help"], 0, "--audio-only"),
    ([], 1, "too few arguments"),
    (["--thread", "not-a-number"], 1, "invalid"),
])
def test_offline_cli(args, expected_code, expected, tmp_path):
    result = subprocess.run(
        ["lux", *args], capture_output=True, text=True, cwd=tmp_path, timeout=15,
    )
    assert result.returncode == expected_code, result.stdout + result.stderr
    assert expected in result.stdout + result.stderr
    assert not list(tmp_path.iterdir()), "offline CLI checks must not download media"
