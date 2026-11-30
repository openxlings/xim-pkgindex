"""Tests for the CoreDNS command-line package."""
from pathlib import Path
import os
import re
import shutil
import subprocess

import pytest

from tests.lib.xpkg_parser import parse_xpkg
from tests.lib.assertions import (
    assert_command_output,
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
    assert_xvm_registered,
)
from tests.lib.platform_utils import skip_if_not, under_test, xlings_home

PKG = "coredns"
PKG_FILE = "pkgs/c/coredns.lua"
VERSION = "1.15.0"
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
    def test_valid_spec(self, meta):
        assert_valid_spec(meta)

    @pytest.mark.static
    def test_valid_type(self, meta):
        assert_valid_type(meta)

    @pytest.mark.static
    def test_no_typos(self):
        assert_no_typos(PKG_FILE)

    @pytest.mark.static
    def test_config_registers_package_name(self, meta):
        assert_config_registers_package_name(meta)

    @pytest.mark.static
    def test_release_matrix_and_upstream_hashes(self):
        _run_lua('''
import = function() end
assert(loadfile(arg[1]))()
assert(package.name == "coredns")
assert(package.programs[1] == "coredns")
assert(package.xvm_enable == true)
assert(package.archs[1] == "x86_64" and package.archs[2] == "aarch64")

local expected = {
    linux = {
        source = "https://github.com/coredns/coredns/releases/download/v${version}/coredns_${version}_linux_${arch_alias}.tgz",
        aliases = { x86_64 = "amd64", aarch64 = "arm64" },
        hashes = {
            x86_64 = "2495c5b8f3fab6d0a336c397f1227b75406d86e6ec7125744a29df9e936ab8cd",
            aarch64 = "73a5bf107c9791d57741ccd59ad138ab00bcd5bb3f62e2e28c999f5c047334a4",
        },
    },
    macosx = {
        source = "https://github.com/coredns/coredns/releases/download/v${version}/coredns_${version}_darwin_${arch_alias}.tgz",
        aliases = { x86_64 = "amd64", aarch64 = "arm64" },
        hashes = {
            x86_64 = "bfafe4fb4dceefee74473b48db74cc449a46036af938c9cf5bc2b292a331dade",
            aarch64 = "fd2836620676aa0c86f003e4ac7eebe0caa89eba6b0ca9ee82242ec39237eb4c",
        },
    },
    windows = {
        source = "https://github.com/coredns/coredns/releases/download/v${version}/coredns_${version}_windows_${arch_alias}.zip",
        aliases = { x86_64 = "amd64" },
        hashes = {
            x86_64 = "873a0a73edba0930c05ec58f4c62cf1e6d19a4564a38e7914bd305e15912f52b",
        },
    },
}

for platform, spec in pairs(expected) do
    local entry = assert(package.xpm[platform], "missing platform " .. platform)
    assert(entry.source == spec.source, "wrong source template for " .. platform)
    assert(entry.latest.ref == "1.15.0", "wrong latest version for " .. platform)
    local version = assert(entry[entry.latest.ref])
    for arch, alias in pairs(spec.aliases) do
        assert(version.arch_alias[arch] == alias, "wrong architecture alias " .. platform .. "/" .. arch)
        local hash = assert(version.sha256[arch], "missing checksum " .. platform .. "/" .. arch)
        assert(hash == spec.hashes[arch], "wrong checksum " .. platform .. "/" .. arch)
        assert(#hash == 64 and hash:match("^%x+$"), "invalid checksum " .. platform .. "/" .. arch)
        local url = entry.source:gsub("%${version}", "1.15.0"):gsub("%${arch_alias}", alias)
        local os_name = platform == "macosx" and "darwin" or platform
        local ext = platform == "windows" and "zip" or "tgz"
        assert(url == "https://github.com/coredns/coredns/releases/download/v1.15.0/coredns_1.15.0_" .. os_name .. "_" .. alias .. "." .. ext,
               "wrong resolved URL " .. platform .. "/" .. arch)
    end
    for arch in pairs(version.sha256) do
        assert(spec.hashes[arch], "unexpected architecture " .. platform .. "/" .. arch)
    end
end
''', PKG_FILE)

    @pytest.mark.static
    def test_install_hooks_for_flat_archives_and_xvm_registration(self):
        _run_lua('''
import = function() end
assert(loadfile(arg[1]))()

local files, dirs = {}, {}
local moves, commands, adds, removes = {}, {}, {}, {}
local archive = "/cache/coredns_1.15.0_linux_amd64.tgz"
local install_dir = "/xpkgs/coredns/1.15.0"
pkginfo = {
    name = function() return "coredns" end,
    version = function() return "1.15.0" end,
    install_file = function() return archive end,
    install_dir = function() return install_dir end,
}
os.isfile = function(path) return files[path] == true end
os.tryrm = function(path) dirs[path] = nil; files[path] = nil end
os.mv = function(source, target)
    assert(files[source], "missing archive binary " .. source)
    files[source] = nil
    files[target] = true
    moves[#moves + 1] = {source, target}
end
fs = { mkdir_p = function(path) dirs[path] = true end }
system = { exec = function(command) commands[#commands + 1] = command end }
payload = {
    unpack = function(options)
        assert(next(options) == nil, "Windows archive must be extracted without a strip")
        os.tryrm(install_dir)
        fs.mkdir_p(install_dir)
        files[install_dir .. "/coredns.exe"] = true
    end,
    require = function(paths)
        assert(#paths == 1)
        assert(files[install_dir .. "/" .. paths[1]], "required payload file missing")
    end,
}
xvm = {
    add = function(name, options) adds[#adds + 1] = {name, options} end,
    remove = function(name) removes[#removes + 1] = name end,
}

files["/cache/coredns"] = true
assert(not installed())
assert(install())
assert(installed())
assert(#moves == 1 and moves[1][1] == "/cache/coredns")
assert(moves[1][2] == install_dir .. "/coredns")
assert(#commands == 1 and commands[1] == 'chmod +x "' .. install_dir .. '/coredns"')
assert(config())
assert(#adds == 1 and adds[1][1] == "coredns")
assert(adds[1][2].bindir == install_dir)
assert(uninstall())
assert(#removes == 1 and removes[1] == "coredns")

files, dirs = {}, {}
archive = "C:/cache/coredns_1.15.0_windows_amd64.zip"
install_dir = "C:/xpkgs/coredns/1.15.0"
assert(not installed())
assert(install())
assert(installed())
assert(files[install_dir .. "/coredns.exe"])
assert(#commands == 1, "Windows install must not start the server or invoke another command")
''', PKG_FILE)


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
    def test_new_api(self):
        assert_uses_new_api(PKG_FILE)

    @pytest.mark.isolation
    def test_no_direct_package_manager(self):
        assert_no_direct_pkg_manager(PKG_FILE)

    @pytest.mark.isolation
    def test_portable_lua_and_libxpkg_imports(self):
        source = Path(PKG_FILE).read_text(encoding="utf-8")
        assert set(re.findall(r'import\("([^"]+)"\)', source)) <= {
            "xim.libxpkg.fs",
            "xim.libxpkg.pkginfo",
            "xim.libxpkg.system",
            "xim.libxpkg.xvm",
            "xim.pkgindex.payload",
        }
        assert not re.search(r"\b(?:path\.|is_host\(|os\.host\(|raise\()", source)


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
    def test_version(self):
        assert_command_output("coredns -version", contains="CoreDNS-1.15.0")

    @pytest.mark.verify
    @skip_if_not("linux")
    def test_plugin_listing(self):
        assert_command_output("coredns -plugins", contains="cache")

    @pytest.mark.verify
    @skip_if_not("linux")
    def test_xvm_registration_and_shim(self, monkeypatch):
        subos_root = Path(xlings_home()) / "subos"
        subos_name = os.environ.get("XLINGS_TEST_SUBOS")
        if not subos_name:
            subos_name = "current" if (subos_root / "current" / ".xlings.json").is_file() else "default"
        workspace = subos_root / subos_name / ".xlings.json"
        assert workspace.is_file(), f"SubOS workspace not found: {workspace}"
        monkeypatch.setenv("XLINGS_TEST_SUBOS", subos_name)
        assert_xvm_registered(PKG)
        shim = subos_root / subos_name / "bin" / PKG
        assert shim.is_file() or shim.is_symlink(), f"CoreDNS shim not found: {shim}"
