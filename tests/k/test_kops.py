"""kOps official binaries: resources, isolated hooks, and offline CLI probes."""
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
    assert_platform_supported,
    assert_required_fields,
    assert_uses_new_api,
    assert_valid_spec,
    assert_valid_type,
    assert_valid_xvm_node_kinds,
    assert_xim_add_succeeds,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG_FILE = "pkgs/k/kops.lua"
VERSION = "1.37.0"
ROOT = Path(__file__).resolve().parents[2]


def run_lua(script):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter unavailable")
    subprocess.run([lua, "-", PKG_FILE], input=script, text=True,
                   capture_output=True, check=True, cwd=ROOT)


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_metadata(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert meta.spec == "2"
        assert_valid_type(meta)
        assert_no_typos(PKG_FILE)
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)
        assert meta.programs == ["kops"]
        for platform in ("linux", "macosx", "windows"):
            assert_platform_supported(meta, platform)

    @pytest.mark.static
    def test_official_resources_and_updater(self):
        run_lua(r'''
function import() end
assert(loadfile(arg[1]))()
local expected = {
    linux = {
        x86_64 = {"amd64", "5a76fc85ab2adae61c6331cbbcb1f3ad459584dfc34e80969ea6c7851a723c84"},
        aarch64 = {"arm64", "03bb4be7831cbd210279abaa36daca2701882a9d95cfa97434427ac38ccb17e9"},
    },
    macosx = {
        x86_64 = {"amd64", "fe78f0150d182021b7d2ee3b9b410f68d6797fc072ccd6c96ac88d32ce089c46"},
        aarch64 = {"arm64", "01c021cdf007ae8de8102c067dc3c5eb35d26e5b6f4fd639e4e3f4b2d64746a0"},
    },
    windows = {
        x86_64 = {"amd64", "0e8ffb18be138fb720d6b9eb414547c3e1d33cbe38e47d8b62ac3b80d0f12d04"},
    },
}
assert(package.xvm_enable and package.ci == nil, "ci.mirror superseded by explicit CN legs")
assert(package.ci == nil, "ci.mirror superseded by explicit CN legs")
for _, p in ipairs({"linux", "macosx", "windows"}) do
    assert(package.xpm[p].source and package.xpm[p].source.CN, "CN leg on " .. p)
end
local au = package.extensions.autoupdate
assert(au.source == "https://github.com/kubernetes/kops/releases")
assert(au.resources.GLOBAL.required and not au.resources.CN)
local count = 0
for platform, arches in pairs(expected) do
    local p = assert(package.xpm[platform])
    assert(p.latest.ref == "1.37.0")
    local entry = p["1.37.0"]
    for arch, pair in pairs(arches) do
        assert(entry.arch_alias[arch] == pair[1])
        assert(entry.sha256[arch] == pair[2])
        local url = p.source.GLOBAL:gsub("%${version}", "1.37.0"):gsub("%${arch_alias}", pair[1])
        local auto = au.resources.GLOBAL.url[platform][arch]:gsub("%${tag}", "v1.37.0")
        assert(url == auto and url:find("https://github.com/kubernetes/kops/releases/download/", 1, true) == 1)
        assert(not url:find("nodeup", 1, true))
        count = count + 1
    end
    for arch in pairs(entry.sha256) do assert(arches[arch]) end
    for arch in pairs(au.resources.GLOBAL.url[platform]) do assert(arches[arch]) end
end
assert(count == 5)
''')

    @pytest.mark.static
    def test_hooks_use_real_payload_assertions(self):
        run_lua(r'''
local files, calls, execs = {}, {}, {}
local src, dir, host = "", "/store/kops/1.37.0", "Linux"
fs = { mkdir_p = function() end }
log = {}
winpath = {}
pkginfo = {
    install_file = function() return src end,
    install_dir = function() return dir end,
    name = function() return "kops" end,
}
xvm = {
    add = function(name, opts) calls[#calls+1] = {"add", name, opts.bindir} end,
    remove = function(name) calls[#calls+1] = {"remove", name} end,
}
system = { exec = function(cmd) execs[#execs+1] = cmd end }
function import(name)
    if name == "xim.pkgindex.payload" then payload = assert(loadfile("libs/payload.lua"))()
    else assert(name:match("^xim%.libxpkg%.") or name == "xim.pkgindex.winpath", name) end
end
os.getenv = function(name) if name == "OS" then return host end end
os.isfile = function(p) return files[p] == true end
os.tryrm = function(d)
    for p in pairs(files) do if p:sub(1, #d + 1) == d .. "/" then files[p] = nil end end
end
local drop_move = false
os.mv = function(s, d)
    assert(files[s]); files[s] = nil
    if not drop_move then files[d] = true end
end
assert(loadfile(arg[1]))()
for _, asset in ipairs({"kops-linux-amd64", "kops-linux-arm64", "kops-darwin-amd64", "kops-darwin-arm64", "kops-windows-amd64"}) do
    files, execs = {}, {}
    src = "/tmp/windows-download/" .. asset
    local win = asset == "kops-windows-amd64"
    local target = dir .. (win and "/kops.exe" or "/kops")
    assert(not installed())
    files[src] = true
    assert(install() and installed() and files[target])
    assert(#execs == (win and 0 or 1))
    if not win then assert(execs[1] == 'chmod +x "' .. target .. '"') end
    files[target] = nil
    assert(not installed())
end
-- OS detection still works when a download cache renames the upstream asset.
files, execs, host, src = {}, {}, "Windows_NT", "C:/cache/content-hash"
files[src] = true
assert(install() and files[dir .. "/kops.exe"] and #execs == 0)
assert(config() and uninstall())
assert(calls[1][1] == "add" and calls[1][2] == "kops" and calls[1][3] == dir)
assert(calls[2][1] == "remove" and calls[2][2] == "kops")
files = {}
assert(not pcall(install), "missing download must fail")
files[src], drop_move = true, true
local ok, err = pcall(install)
assert(not ok and tostring(err):find("kops.exe", 1, true), "missing installed binary must be named")
''')


class TestIsolation:
    @pytest.mark.isolation
    @pytest.mark.parametrize("check", [
        assert_no_exec_xvm, assert_no_bashrc_modification,
        assert_no_direct_path_modification, assert_no_direct_pkg_manager,
        assert_uses_new_api,
    ])
    def test_subos_policy(self, check):
        check(PKG_FILE)

    @pytest.mark.isolation
    def test_portable_imports_and_no_cluster_side_effects(self):
        src = (ROOT / PKG_FILE).read_text()
        assert set(re.findall(r'import\("([^"]+)"\)', src)) == {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.system",
            "xim.libxpkg.xvm", "xim.pkgindex.payload",
        }
        assert not re.search(r'\b(?:path\.|os\.host\(|is_host\(|raise\(|try\s*\{)', src)
        assert not re.search(r'(?:create cluster|update cluster|kubeconfig|credentials)', src)


class TestIndex:
    @pytest.mark.index
    def test_register(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test("kops", VERSION), timeout=300)


class TestVerify:
    @pytest.mark.verify
    @pytest.mark.parametrize("args,expected", [
        (["version"], "Client version: " + VERSION),
        (["--help"], "kops"),
    ])
    def test_offline_cli(self, args, expected):
        home = Path(xlings_home())
        suffix = ".exe" if os.name == "nt" else ""
        for subos in ("current", "default"):
            binary = home / "subos" / subos / "bin" / ("kops" + suffix)
            if binary.is_file():
                break
        else:
            pytest.fail("kops shim missing from isolated home")
        proc = subprocess.run([str(binary), *args], capture_output=True,
                              text=True, timeout=15)
        assert proc.returncode == 0, proc.stdout + proc.stderr
        expected = expected.replace(VERSION, os.environ.get("XLINGS_TEST_VERSION", VERSION))
        assert expected in proc.stdout + proc.stderr
