"""Xplr release metadata, isolation, lifecycle, and CLI coverage."""
import os
from pathlib import Path
import re
import shutil
import subprocess

import pytest

from tests.lib.xpkg_parser import parse_xpkg
from tests.lib.assertions import (
    assert_required_fields, assert_valid_spec, assert_valid_type,
    assert_no_typos, assert_valid_xvm_node_kinds,
    assert_no_exec_xvm, assert_no_bashrc_modification,
    assert_no_direct_path_modification, assert_uses_new_api,
    assert_no_direct_pkg_manager, assert_xim_add_succeeds,
    assert_install_succeeds, assert_xvm_registered,
)
from tests.lib.platform_utils import current_platform, under_test, xlings_home

PKG = "xplr"
PKG_FILE = "pkgs/x/xplr.lua"
VERSION = "1.2.2"
HASHES = {
    "linux": {
        "x86_64": "3e0b6681d9155dc7201d0a964511fafaefe9a4c777ed19443738c5d7bd14ee3a",
        "aarch64": "bda62fc9bf323e25e5e667c584e44328ca481981f72cafd3c2441107fc7a3755",
    },
    "macosx": {
        "x86_64": "b3428131bd657cbf04be7005a8bd2fb5578898f71b1b2dfcf09c99fda8ba66fa",
        "aarch64": "4f5ad87592478341f575bda135f364d82be91554edc70566f71571236c8fd3ad",
    },
}
SUPPORTED = pytest.mark.skipif(current_platform() not in HASHES, reason="No official binary for this platform")


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


def _lua(script):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter unavailable")
    result = subprocess.run([lua, "-", PKG_FILE], input=script, text=True, capture_output=True, timeout=10)
    assert result.returncode == 0, result.stdout + result.stderr


class TestStatic:
    @pytest.mark.static
    def test_metadata(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_valid_xvm_node_kinds(meta)
        assert_no_typos(PKG_FILE)
        assert meta.spec == "2"
        assert meta.name == PKG
        assert meta.programs == [PKG]
        assert set(meta.platforms) == set(HASHES)

    @pytest.mark.static
    def test_verified_resources(self):
        expected = "\n".join(
            f'assert(package.xpm.{platform}["{VERSION}"].sha256.{arch} == "{digest}")'
            for platform, arches in HASHES.items() for arch, digest in arches.items()
        )
        _lua('''
import = function() end
dofile(arg[1])
assert(package.xpm.source == "https://github.com/sayanarijit/xplr/releases/download/v${version}/xplr-${arch_alias}.tar.gz")
assert(#package.archs == 2)
assert(package.xpm.linux.latest.ref == "1.2.2")
assert(package.xpm.macosx.latest.ref == "1.2.2")
assert(package.xpm.linux["1.2.2"].arch_alias.x86_64 == "linux")
assert(package.xpm.linux["1.2.2"].arch_alias.aarch64 == "linux-aarch64")
assert(package.xpm.macosx["1.2.2"].arch_alias.x86_64 == "macos")
assert(package.xpm.macosx["1.2.2"].arch_alias.aarch64 == "macos-aarch64")
local deps = package.xpm.linux.deps.runtime
assert(#deps == 2 and deps[1] == "xim:glibc@>=2.39" and deps[2] == "xim:gcc-runtime@15.1.0")
local auto = package.extensions.autoupdate
assert(auto.source == "https://github.com/sayanarijit/xplr/releases")
for platform, section in pairs(auto.resources.GLOBAL.url) do
    for arch, url in pairs(section) do
        local alias = package.xpm[platform]["1.2.2"].arch_alias[arch]
        assert(url == "https://github.com/sayanarijit/xplr/releases/download/${tag}/xplr-" .. alias .. ".tar.gz")
    end
end
''' + expected)

    @pytest.mark.static
    def test_flat_archive_hooks(self):
        _lua('''
import = function() end
dofile(arg[1])
local archive, dir = "/cache/xplr-linux.tar.gz", "/packages/xplr/1.2.2"
local files, commands, registrations, removals = {}, {}, {}, {}
pkginfo = { install_file = function() return archive end, install_dir = function() return dir end }
os.isfile = function(p) return files[p] == true end
os.tryrm = function(p) assert(p == dir); files[dir .. "/xplr"] = nil end
fs = { mkdir_p = function(p) assert(p == dir) end }
system = { exec = function(cmd)
    commands[#commands + 1] = cmd
    if cmd:match("^tar ") then files[dir .. "/xplr"] = true end
end }
os.mv = function(src, dst)
    assert(src == "/cache/xplr" and dst == dir .. "/xplr")
    files[dst], files[src] = files[src], nil
end
xvm = {
    add = function(name, opt) registrations[#registrations + 1] = name; assert(opt.bindir == dir) end,
    remove = function(name) removals[#removals + 1] = name end,
}
assert(not installed())
files[archive] = true
assert(install() and installed())
assert(commands[1] == 'tar -xzf "/cache/xplr-linux.tar.gz" -C "/packages/xplr/1.2.2"')
assert(commands[2] == 'chmod +x "/packages/xplr/1.2.2/xplr"')
files[archive], files["/cache/xplr"] = nil, true
assert(install() and installed())
assert(not files["/cache/xplr"])
files[dir .. "/xplr"] = nil
assert(not installed())
local ok, err = pcall(install)
assert(not ok and err:find("missing archive", 1, true))
files[archive] = true
system.exec = function() end
ok, err = pcall(install)
assert(not ok and err:find("missing executable", 1, true))
assert(config() and registrations[1] == "xplr" and #registrations == 1)
assert(uninstall() and removals[1] == "xplr" and #removals == 1)
''')


class TestIsolation:
    @pytest.mark.isolation
    def test_no_host_mutations(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)

    @pytest.mark.isolation
    def test_portable_runtime_api(self):
        src = Path(PKG_FILE).read_text()
        assert set(re.findall(r'import\("([^"]+)"\)', src)) == {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.system", "xim.libxpkg.xvm",
        }
        assert not re.search(r'\b(?:path\.|os\.host\(|os\.arch\(|os\.curdir\(|raise\(|is_host\()', src)


class TestIndex:
    @pytest.mark.index
    def test_registration(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    @SUPPORTED
    def test_install(self):
        assert_install_succeeds(under_test(PKG, VERSION))


class TestVerify:
    def _run(self, *args):
        subos = Path(xlings_home()) / "subos"
        names = (os.environ.get("XLINGS_TEST_SUBOS", "current"), "current", "default")
        bindir = next((subos / name / "bin" for name in names
                       if (subos / name / "bin" / PKG).is_file()), None)
        assert bindir, "Missing installed xplr shim"
        return subprocess.run([str(bindir / PKG), *args], capture_output=True, text=True, timeout=15)

    @pytest.mark.verify
    @SUPPORTED
    def test_version(self):
        result = self._run("--version")
        assert result.returncode == 0, result.stderr
        assert result.stdout.strip() == f"xplr {VERSION}"

    @pytest.mark.verify
    @SUPPORTED
    def test_help(self):
        result = self._run("--help")
        assert result.returncode == 0, result.stderr
        assert "--read-only" in result.stdout and "--config" in result.stdout

    @pytest.mark.verify
    @SUPPORTED
    def test_xvm_registration(self):
        assert_xvm_registered(PKG)
