"""Package contract, isolation, hooks, and installed erd CLI checks."""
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
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG_FILE = "pkgs/e/erdtree.lua"
ROOT = Path(__file__).resolve().parents[2]


def run_lua(script, *args):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter unavailable")
    return subprocess.run(
        [lua, "-", *args], input=script, text=True, capture_output=True,
        check=True, cwd=ROOT,
    ).stdout


class TestStatic:
    @pytest.mark.static
    def test_metadata(self):
        meta = parse_xpkg(PKG_FILE)
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_no_typos(PKG_FILE)
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)
        assert meta.programs == ["erd"]
        assert set(meta.platforms) == {"linux", "macosx", "windows"}

    @pytest.mark.static
    def test_verified_resource_matrix(self):
        run_lua('''
import = function() end
dofile(arg[1])
assert(package.spec == "2")
assert(package.name == "erdtree")
assert(package.xvm_enable)
local expected = {
    linux = {
        x86_64 = "bfa4ebea71f59fdc175f67451c0b42b23a0cd2873ac44648857e14f0d3a78c98",
        aarch64 = "5ad6d70a7ba9636f80a724e669e7ffe9daf2370f8a3f6095e33779e166ced4c2",
    },
    macosx = {
        x86_64 = "ba817e64b09e2f2505c8ce71df941aa5d73046d5bebdff83b656541cdbead688",
        aarch64 = "58cda585024b437550eafec1a5c7fbdbc917153e3b2f09571637f941a48d265f",
    },
    windows = {
        x86_64 = "df359e20e5a38384c27b98667d780c5bd5ab1ce4bac739a5fa9c5ed25511a0a1",
    },
}
local auto = assert(package.extensions.autoupdate)
assert(auto.source == "https://github.com/solidiquis/erdtree/releases")
assert(auto.resources.CN == nil)
for platform, hashes in pairs(expected) do
    local section = assert(package.xpm[platform])
    assert(section.latest.ref == "3.1.2")
    assert(section.source:find("https://github.com/solidiquis/erdtree/releases/download/", 1, true) == 1)
    local pins = assert(section["3.1.2"].sha256)
    for arch, hash in pairs(hashes) do
        assert(pins[arch] == hash, platform .. "/" .. arch)
        local runtime_url = section.source:gsub("%${version}", "3.1.2"):gsub("%${arch}", arch)
        local template = assert(auto.resources.GLOBAL.url[platform][arch])
        local update_url = template:gsub("%${tag}", "v3.1.2"):gsub("%${version}", "3.1.2")
        assert(runtime_url == update_url)
    end
    for arch in pairs(pins) do assert(hashes[arch], "unverified target") end
end
assert(package.xpm.windows.deps.runtime[1] == "xim:vcruntime")
assert(package.xpm.linux.deps == nil)
assert(package.xpm.macosx.deps == nil)
''', PKG_FILE)

    @pytest.mark.static
    @pytest.mark.parametrize("windows", [False, True])
    def test_hooks_and_payload_validation(self, windows):
        run_lua('''
import = function() end
payload = assert(loadfile("libs/payload.lua"))()
dofile(arg[1])
local win = arg[2] == "windows"
local files, calls, adds, removes = {}, {}, {}, {}
local dir = win and "C:/pkg dir/erdtree" or "/pkg dir/erdtree"
local source = win and "C:/cache/erd.exe" or "/cache/erd.tar.gz"
local exe = dir .. (win and "/erd.exe" or "/erd")
local emit_payload = true
local crt_files = {"C:/crt/bin/vcruntime140.dll", "C:/crt/bin/msvcp140.dll"}
os.getenv = function(key) if win and key == "OS" then return "Windows_NT" end end
os.isfile = function(path) return files[path] == true end
pkginfo = {
    name = function() return "erdtree" end,
    install_dir = function() return dir end,
    install_file = function() return source end,
    dep_install_dir = function(name) assert(name == "xim:vcruntime"); return "C:/crt" end,
}
fs = {
    mkdir_p = function(path) assert(path == dir) end,
    files = function(path) assert(path == "C:/crt/bin"); return crt_files end,
}
os.cp = function(from, to)
    table.insert(calls, {from, to})
    if emit_payload then files[to] = true end
end
shell = { exec = function(argv)
    table.insert(calls, argv)
    if argv[1] == "tar" then
        assert(argv[2] == "-xzf" and argv[3] == source and argv[4] == "-C" and argv[5] == dir)
        if emit_payload then files[exe] = true end
    else
        assert(argv[1] == "chmod" and argv[2] == "+x" and argv[3] == exe)
    end
end }
xvm = {
    add = function(name, options) table.insert(adds, {name, options}) end,
    remove = function(name) table.insert(removes, name) end,
}
assert(not installed())
assert(install())
assert(installed())
assert(#calls == (win and 3 or 2))
if win then
    assert(calls[1][1] == source and calls[1][2] == exe)
    assert(calls[2][1] == "C:/crt/bin/vcruntime140.dll")
    assert(calls[2][2] == dir .. "/vcruntime140.dll")
    assert(calls[3][1] == "C:/crt/bin/msvcp140.dll")
    assert(calls[3][2] == dir .. "/msvcp140.dll")
    local saved = crt_files
    crt_files = {}
    assert(not installed(), "an empty runtime provider is not usable")
    local ok, err = pcall(install)
    assert(not ok and err:find("missing or empty", 1, true))
    crt_files = saved
    files[dir .. "/vcruntime140.dll"] = nil
    assert(not installed(), "runtime DLL is part of the installed contract")
end
files[exe] = nil
assert(not installed())
emit_payload = false
local ok, err = pcall(install)
assert(not ok and err:find("files missing", 1, true) and err:find("erd", 1, true))
assert(config())
assert(#adds == 2)
assert(adds[1][1] == "erd" and adds[1][2].bindir == dir)
assert(adds[2][1] == "erdtree" and adds[2][2].type == "group")
assert(uninstall())
assert(#removes == 2 and removes[1] == "erd" and removes[2] == "erdtree")
''', PKG_FILE, "windows" if windows else "posix")


class TestIsolation:
    @pytest.mark.isolation
    def test_isolated_hooks(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        text = (ROOT / PKG_FILE).read_text()
        assert set(re.findall(r'import\("([^"]+)"\)', text)) <= {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.xvm",
            "xim.pkgindex.payload", "xim.pkgindex.shell",
        }
        assert not re.search(r"\b(?:path\.|os\.host\(|is_host\(|raise\(|try\s*\{)", text)


class TestIndex:
    @pytest.mark.index
    def test_registration(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test("erdtree"))


class TestVerify:
    @pytest.mark.verify
    def test_version_and_tree(self, tmp_path):
        executable = "erd.exe" if os.name == "nt" else "erd"
        matches = list((Path(xlings_home()) / "data" / "xpkgs").glob(
            "*-x-erdtree/*/" + executable
        ))
        assert matches, "installed erd payload is missing"
        binary = str(matches[0])
        version = subprocess.run([binary, "--version"], capture_output=True, text=True, check=True)
        assert "erdtree 3.1.2" in version.stdout
        (tmp_path / "package-proof.txt").write_text("erdtree smoke check\n")
        result = subprocess.run(
            [binary, "--no-config", "--color", "none", str(tmp_path)],
            capture_output=True, text=True, check=True,
        )
        assert "package-proof.txt" in result.stdout

    @pytest.mark.verify
    def test_routing(self):
        assert_xvm_registered("erd")
        assert_xvm_registered("erdtree")
