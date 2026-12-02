"""PowerShell release resources, archive landing and cross-platform pwsh routing."""
import json
import os
from pathlib import Path
import re
import shutil
import subprocess

import pytest

from tests.lib.assertions import (
    assert_config_registers_package_name,
    assert_no_bashrc_modification,
    assert_no_direct_path_modification,
    assert_no_direct_pkg_manager,
    assert_no_exec_xvm,
    assert_required_fields,
    assert_uses_new_api,
    assert_valid_spec,
    assert_valid_type,
    assert_valid_xvm_node_kinds,
    assert_xim_add_succeeds,
)
from tests.lib.xpkg_parser import parse_xpkg

PKG_FILE = "pkgs/p/powershell.lua"
VERSION = "7.7.0"
ROOT = Path(__file__).resolve().parents[2]


def _lua(script):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter unavailable")
    result = subprocess.run(
        [lua, "-", PKG_FILE], input=script, text=True,
        capture_output=True, cwd=ROOT, timeout=20,
    )
    assert result.returncode == 0, result.stdout + result.stderr


@pytest.mark.static
class TestStatic:
    def test_metadata(self):
        meta = parse_xpkg(PKG_FILE)
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_valid_xvm_node_kinds(meta)
        assert_config_registers_package_name(meta)
        assert meta.spec == "2"
        assert meta.programs == ["pwsh"]
        assert set(meta.platforms) == {"linux", "macosx", "windows"}

    def test_exact_official_archives_and_hashes(self):
        _lua(r'''
import = function() end
dofile(arg[1])
assert(#package.archs == 2)
assert(package.archs[1] == "x86_64" and package.archs[2] == "aarch64")
assert(package.extensions == nil, "no unverified updater is configured")
local expected = {
    linux = {
        tail = "linux-",
        names = { x86_64 = "x64", aarch64 = "arm64" },
        hashes = {
            x86_64 = "c89d9c682d2c403dfe726f3df948e359675235a5bd6fab535776de69729ca0cb",
            aarch64 = "e59c89776eaa59790d44b3edd14277435225ab08b6e7603763101b89de83d935",
        },
        ext = ".tar.gz",
    },
    macosx = {
        tail = "osx-",
        names = { x86_64 = "x64", aarch64 = "arm64" },
        hashes = {
            x86_64 = "61906bf8f407ef5cc263874c904c551d69fbb61d42dbd8f848a461ec47bf68b5",
            aarch64 = "76449f078f30193fce9cdf6610b77fda14f4224cafcbdf230245ec0dab9ef10d",
        },
        ext = ".tar.gz",
    },
    windows = {
        tail = "win-",
        names = { x86_64 = "x64", aarch64 = "arm64" },
        hashes = {
            x86_64 = "7c74e03b20a75b59715847439d046a6214b1863ee79b187872980f139bb4a05f",
            aarch64 = "5dc7440cd98f0ba786a44d7db9205df5058474fd4db143caf7171e8375f34f75",
        },
        ext = ".zip",
    },
}
for platform, target in pairs(expected) do
    local p = assert(package.xpm[platform])
    assert(p.latest.ref == "7.7.0")
    local entry = assert(p[p.latest.ref])
    local source = "https://github.com/PowerShell/PowerShell/releases/download/v${version}/"
    local prefix = platform == "windows" and "PowerShell-" or "powershell-"
    assert(p.source == source .. prefix .. "${version}-" .. target.tail .. "${arch_alias}" .. target.ext)
    local count = 0
    for arch, name in pairs(target.names) do
        assert(entry.arch_alias[arch] == name)
        local hash = assert(entry.sha256[arch])
        assert(hash == target.hashes[arch] and #hash == 64 and hash:match("^%x+$"))
        local url = p.source:gsub("%${version}", "7.7.0"):gsub("%${arch_alias}", name)
        assert(url == "https://github.com/PowerShell/PowerShell/releases/download/v7.7.0/"
            .. prefix .. "7.7.0-" .. target.tail .. name .. target.ext)
        count = count + 1
    end
    assert(count == 2)
end
''')

    @pytest.mark.parametrize("windows", [False, True])
    def test_install_payload_and_pwsh_routing(self, windows):
        archive = (
            r"C:\cache dir\PowerShell-7.7.0-win-x64.zip"
            if windows else "/cache dir/powershell-7.7.0-linux-x64.tar.gz"
        )
        script = r'''
import = function() end
dofile(arg[1])
local win = __WINDOWS__
local archive = __ARCHIVE__
local dir = win and "C:/install dir" or "/install dir"
local files, commands, materialize = {}, {}, true
pkginfo = {
    install_file = function() return archive end,
    install_dir = function() return dir end,
    name = function() return "powershell" end,
}
os.host = function() return win and "windows" or "linux" end
os.getenv = function(key) assert(key == "SystemRoot"); return "C:\\Windows" end
os.isfile = function(path) return files[path] == true end
os.isdir = function() return false end
os.tryrm = function(path) assert(path == dir); files = {} end
fs = { mkdir_p = function(path) assert(path == dir) end }
log = { info = function() end }
winpath = { native = function(path) return path:gsub("/", "\\\\") end }
system = { exec = function(command)
    commands[#commands + 1] = command
    if materialize then
        files[dir .. "/pwsh" .. (win and ".exe" or "")] = true
        files[dir .. "/pwsh.dll"] = true
    end
end }
shell = dofile("libs/shell.lua")
payload = dofile("libs/payload.lua")
assert(not installed(), "an empty install directory is not installed")
assert(install())
assert(installed())
assert(files[dir .. "/pwsh" .. (win and ".exe" or "")])
assert(files[dir .. "/pwsh.dll"])
if win then
    assert(#commands == 1)
    assert(commands[1]:find("C:\\Windows\\System32\\tar.exe -xf", 1, true) == 1)
    assert(commands[1]:find("C:\\cache dir\\PowerShell-7.7.0-win-x64.zip", 1, true))
else
    assert(#commands == 2)
    assert(commands[1]:find("'-xzf'", 1, true))
    assert(commands[1]:find("'" .. archive .. "'", 1, true))
    assert(commands[1]:find("'-C'", 1, true))
    assert(commands[2]:find("'chmod' '+x' '" .. dir .. "/pwsh'", 1, true) == 1)
end
local added, removed = 0, 0
xvm = {
    add = function(name, options)
        assert(name == "pwsh" and options.bindir == dir)
        added = added + 1
    end,
    remove = function(name) assert(name == "pwsh"); removed = removed + 1 end,
}
assert(config() and added == 1)
assert(uninstall() and removed == 1)
materialize = false
local ok, err = pcall(install)
assert(not ok and err:find("files missing", 1, true) and err:find("pwsh", 1, true))
assert(not installed())
archive = ""
ok, err = pcall(install)
assert(not ok and err:find("install_file is empty", 1, true))
'''.replace("__WINDOWS__", "true" if windows else "false").replace(
            "__ARCHIVE__", json.dumps(archive)
        )
        _lua(script)


@pytest.mark.isolation
class TestIsolation:
    def test_no_host_environment_mutation(self):
        for check in (
            assert_no_bashrc_modification, assert_no_direct_path_modification,
            assert_no_direct_pkg_manager, assert_no_exec_xvm, assert_uses_new_api,
        ):
            check(PKG_FILE)
        source = (ROOT / PKG_FILE).read_text()
        assert not re.search(r"\b(?:path\.|os\.host\(|os\.setenv\(|os\.addenv\(|raise\()", source)
        imports = re.findall(r'import\("([^"]+)"\)', source)
        assert set(imports) <= {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.system",
            "xim.libxpkg.xvm", "xim.pkgindex.payload", "xim.pkgindex.shell",
        }


@pytest.mark.index
class TestIndex:
    def test_registration(self):
        assert_xim_add_succeeds(PKG_FILE)
