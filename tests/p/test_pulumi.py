"""Pulumi CLI release metadata, archive landing, xvm routing and isolation."""
import re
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
    assert_required_fields,
    assert_uses_new_api,
    assert_valid_spec,
    assert_valid_type,
    assert_valid_xvm_node_kinds,
    assert_xim_add_succeeds,
)
from tests.lib.xpkg_parser import parse_xpkg

PKG_FILE = "pkgs/p/pulumi.lua"
ROOT = Path(__file__).resolve().parents[2]


def _lua(script, *args):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter unavailable")
    result = subprocess.run(
        [lua, "-", PKG_FILE, *args], input=script, text=True,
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
        assert meta.name == "pulumi"
        assert meta.programs == ["pulumi"]
        assert set(meta.platforms) == {"linux", "macosx", "windows"}

    def test_official_archives_and_checksums(self):
        _lua(r'''
import = function() end
dofile(arg[1])
local expected = {
    linux = {
        x86_64 = {"linux-x64.tar.gz", "bc1b25c6ae82793ba1f0b890b2a6c0d380652694e42e8a2556736071eda9f583"},
        aarch64 = {"linux-arm64.tar.gz", "35de8596e629caf1556ac7560cdbd5b09a07a096dda0e0dd035d09bb5a3287cb"},
    },
    macosx = {
        x86_64 = {"darwin-x64.tar.gz", "2130033223f138d79a4d3ea6d7d9c33b2500e77b59b2e153f2aaa49b0908f446"},
        aarch64 = {"darwin-arm64.tar.gz", "cf1c6c0089364a6516ca8a49dc0c3f6b4337f0e634309a2864396e3c6036c591"},
    },
    windows = {
        x86_64 = {"windows-x64.zip", "e8fab3d2f8d1501524d0ef8fcfc7aaa5ea9e5ef35d4ecf6f7b17a43980ed8bb5"},
        aarch64 = {"windows-arm64.zip", "6656e114bbea7584d1740dde279920bca39654389fdea498df7733a999cc6262"},
    },
}
assert(package.name == "pulumi")
assert(package.archs[1] == "x86_64" and package.archs[2] == "aarch64")
for platform, arches in pairs(expected) do
    local p = assert(package.xpm[platform])
    assert(p.latest.ref == "3.278.0")
    for arch, want in pairs(arches) do
        local resource = assert(p["3.278.0"][arch])
        assert(resource.url == "https://github.com/pulumi/pulumi/releases/download/v3.278.0/pulumi-v3.278.0-" .. want[1])
        assert(resource.sha256 == want[2] and #resource.sha256 == 64)
    end
end
assert(package.extensions == nil, "do not enable automatic updates without a verified updater")
''')

    @pytest.mark.parametrize("target", ["linux", "macosx", "windows", "windows-extracted"])
    def test_archive_install_and_payload_validation(self, target):
        _lua(r'''
import = function() end
dofile(arg[1])
local win = arg[2]:match("^windows") ~= nil
local preextracted = arg[2] ~= "windows"
local source = win and "C:/cache dir/pulumi/bin" or "/cache dir/pulumi"
local archive = win and "C:\\cache dir\\pulumi-windows-arm64.zip"
    or "/cache dir/pulumi-" .. arg[2] .. ".tar.gz"
local dir, executable = "/isolated home/pulumi", win and "pulumi.exe" or "pulumi"
local files, commands, materialize = {}, {}, true
pkginfo = {
    install_file = function() return archive end,
    install_dir = function() return dir end,
    name = function() return "pulumi" end,
}
os.host = function() return win and "windows" or "linux" end
os.getenv = function(key) assert(key == "SystemRoot"); return "C:/Windows" end
os.isfile = function(path) return files[path] == true end
os.isdir = function(path) return preextracted and path == source end
os.tryrm = function(path) assert(path == dir); files = {} end
os.mv = function(src, dst)
    assert(src == source and dst == dir)
    if materialize then files[dir .. "/" .. executable] = true end
end
fs = { mkdir_p = function(path)
    assert(path == dir or path == "/isolated home")
end }
log = { info = function() end }
winpath = { native = function(path) return path:gsub("/", "\\") end }
system = { exec = function(command)
    commands[#commands + 1] = command
    if materialize then files[dir .. "/" .. executable] = true end
end }
payload = dofile("libs/payload.lua")
assert(not installed(), "an empty payload is not installed")
assert(install() and installed())
assert(files[dir .. "/" .. executable])
if win and not preextracted then
    assert(#commands == 1)
    assert(commands[1]:find("C:\\Windows\\System32\\tar.exe -xf", 1, true) == 1)
    assert(commands[1]:find("--strip-components=2", 1, true))
else
    assert(#commands == 0, "move the framework's pre-extracted binaries directory")
end
materialize = false
local ok, err = pcall(install)
assert(not ok and err:find("files missing", 1, true) and err:find(executable, 1, true))
assert(not installed())
archive = ""
ok, err = pcall(install)
assert(not ok and err:find("install_file is empty", 1, true))
''', target)

    def test_xvm_routing_and_uninstall(self):
        _lua(r'''
import = function() end
dofile(arg[1])
pkginfo = { install_dir = function() return "/isolated/pulumi" end }
local added, removed = 0, 0
xvm = {
    add = function(name, options)
        assert(name == "pulumi" and options.bindir == "/isolated/pulumi")
        added = added + 1
    end,
    remove = function(name) assert(name == "pulumi"); removed = removed + 1 end,
}
assert(config() and added == 1)
assert(uninstall() and removed == 1)
''')


@pytest.mark.isolation
class TestIsolation:
    def test_no_host_environment_mutation(self):
        for check in (
            assert_no_bashrc_modification,
            assert_no_direct_path_modification,
            assert_no_direct_pkg_manager,
            assert_no_exec_xvm,
            assert_uses_new_api,
        ):
            check(PKG_FILE)
        source = (ROOT / PKG_FILE).read_text()
        assert not re.search(r"\b(?:path\.|os\.host\(|os\.setenv\(|os\.addenv\(|raise\()", source)
        imports = re.findall(r'import\("([^"]+)"\)', source)
        assert set(imports) <= {
            "xim.libxpkg.pkginfo", "xim.libxpkg.xvm", "xim.pkgindex.payload",
        }


@pytest.mark.index
class TestIndex:
    def test_registration(self):
        assert_xim_add_succeeds(PKG_FILE)
