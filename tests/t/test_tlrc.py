"""Tests for the tlrc package."""
import re
import shutil
import subprocess
from pathlib import Path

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
    assert_uninstall_succeeds,
    assert_uses_new_api,
    assert_valid_spec,
    assert_valid_type,
    assert_valid_xvm_node_kinds,
    assert_xim_add_succeeds,
    assert_xvm_registered,
    assert_command_output,
)
from tests.lib.platform_utils import skip_if_not, under_test
from tests.lib.xpkg_parser import parse_xpkg

PKG = "tlrc"
PKG_FILE = "pkgs/t/tlrc.lua"
VERSION = "1.13.1"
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
        timeout=15,
        cwd=REPO,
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
        assert_valid_xvm_node_kinds(meta)
        assert_config_registers_package_name(meta)
        assert_no_typos(PKG_FILE)
        assert meta.spec == "2"
        assert meta.programs == ["tlrc"]

    @pytest.mark.static
    def test_resource_and_autoupdate_matrix(self):
        _run_lua('''
import = function() end
dofile(arg[1])
local version = arg[2]
assert(package.programs[1] == "tlrc" and #package.programs == 1)
local auto = assert(package.extensions.autoupdate)
assert(auto.source == "https://github.com/tldr-pages/tlrc/releases")
assert(auto.resources.GLOBAL.required == true)
local expected = {
    linux = {
        x86_64 = "e63b80e180b956ae2114c39d7fb10e607ffaa46b6d8c370d90868389a228584d",
        aarch64 = "f2e52e567d22301ea926095eef97daefe2a60c2bea6222ecc27136a9c338e9f7",
    },
    macosx = {
        x86_64 = "2db4a3c772ae30243cd6bb4231cc43eff005d311618666af91e49662310b8e8b",
        aarch64 = "7dd8c585da66c9977ecff5d50a93c4c77a946322668b7ab2e0082dd07d11eddf",
    },
    windows = {
        x86_64 = "8b85477c935365008214be7a5fd319c56855175ff0c4e8cc2d01fa94accdd210",
    },
}
for platform, hashes in pairs(expected) do
    local section = assert(package.xpm[platform], "missing platform " .. platform)
    assert(section.latest.ref == version)
    for arch, hash in pairs(hashes) do
        assert(section[version].sha256[arch] == hash, platform .. "/" .. arch)
        local xpm_url = section.source:gsub("%${version}", version):gsub("%${arch}", arch)
        local auto_url = auto.resources.GLOBAL.url[platform][arch]
        local release_url = auto_url:gsub("%${tag}", "v" .. version)
        assert(xpm_url == release_url, platform .. "/" .. arch .. " URL mismatch")
    end
    for arch in pairs(section[version].sha256) do
        assert(hashes[arch], "unexpected hash for " .. platform .. "/" .. arch)
    end
    for arch in pairs(auto.resources.GLOBAL.url[platform]) do
        assert(hashes[arch], "unexpected autoupdate asset for " .. platform .. "/" .. arch)
    end
end
assert(package.xpm.windows.deps.runtime[1] == "xim:vcruntime")
assert(package.xpm.windows[version].sha256.aarch64 == nil)
''', PKG_FILE, VERSION)

    @pytest.mark.static
    def test_install_hooks_rename_and_check_payload(self):
        _run_lua('''
import = function() end
dofile(arg[1])
local files, dirs, commands, added, removed = {}, {}, {}, nil, nil
local archive = "/cache/tlrc-v1.13.1-x86_64-unknown-linux-musl.tar.gz"
local dir = "/xpkgs/tlrc/1.13.1"
local runtime = {"/runtime/bin/vcruntime140.dll", "/runtime/bin/msvcp140.dll"}
pkginfo = {
    install_file = function() return archive end,
    install_dir = function() return dir end,
    dep_install_dir = function(name) assert(name == "xim:vcruntime"); return "/runtime" end,
}
os.isfile = function(path) return files[path] == true end
os.tryrm = function(path)
    dirs[path] = nil
    for file in pairs(files) do
        if file:sub(1, #path + 1) == path .. "/" then files[file] = nil end
    end
end
os.mv = function(src, dst) assert(files[src], "missing " .. src); files[src] = nil; files[dst] = true end
os.cp = function(src, dst) assert(files[src], "missing " .. src); files[dst] = true end
fs = {
    mkdir_p = function(path) dirs[path] = true end,
    files = function(path) assert(path == "/runtime/bin"); return runtime end,
}
shell = {
    exec = function(args)
        commands[#commands + 1] = args
        if args[1] == "tar" then files[dir .. "/tldr"] = true end
    end,
}
payload = {
    unpack = function() files[dir .. "/tldr.exe"] = true end,
    present = function(names)
        for _, name in ipairs(names) do
            if not files[dir .. "/" .. name] then return false end
        end
        return true
    end,
    require = function(names)
        assert(payload.present(names), "missing installed payload")
        return true
    end,
}
xvm = {
    add = function(name, options) added = name; assert(options.bindir == dir) end,
    remove = function(name) removed = name end,
}

assert(not installed())
assert(install() and installed())
assert(files[dir .. "/tlrc"] and not files[dir .. "/tldr"])
assert(commands[1][1] == "tar" and commands[2][1] == "chmod")
assert(config() and added == "tlrc")
assert(uninstall() and removed == "tlrc")

files, dirs, commands = {}, {}, {}
archive = "C:/cache/tlrc-v1.13.1-x86_64-pc-windows-msvc.zip"
for _, path in ipairs(runtime) do files[path] = true end
assert(not installed())
assert(install() and installed())
assert(files[dir .. "/tlrc.exe"] and not files[dir .. "/tldr.exe"])
assert(files[dir .. "/vcruntime140.dll"] and files[dir .. "/msvcp140.dll"])
files[dir .. "/vcruntime140.dll"] = nil
assert(not installed(), "missing app-local CRT must invalidate installed()")
assert(config() and added == "tlrc")
assert(uninstall() and removed == "tlrc")
''', PKG_FILE)


class TestIsolation:
    @pytest.mark.isolation
    def test_subos_only(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        source = Path(PKG_FILE).read_text(encoding="utf-8")
        assert not re.search(r'\bxvm\.add\("tldr"', source)


class TestIndex:
    @pytest.mark.index
    def test_registration(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycleAndVerify:
    @pytest.mark.lifecycle
    @pytest.mark.verify
    @skip_if_not("linux")
    def test_install_command_and_remove(self):
        assert_xim_add_succeeds(PKG_FILE)
        package = under_test(PKG, VERSION)
        assert_install_succeeds(package)
        try:
            assert_xvm_registered("tlrc")
            assert_command_output("tlrc --version", contains=VERSION)
        finally:
            assert_uninstall_succeeds(package)
