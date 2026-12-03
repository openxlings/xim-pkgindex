"""Pueue client/daemon payload, isolation, and native command checks."""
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
from tests.lib.platform_utils import current_arch, current_platform, under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "pueue"
PKG_FILE = "pkgs/p/pueue.lua"
VERSION = "4.0.5"
ROOT = Path(__file__).resolve().parents[2]
TARGETS = {
    "x86_64-unknown-linux-musl": "de73266add8b61d622bd011a078929a2a788609b7e8511fb07e9162e6977ad7e",
    "aarch64-unknown-linux-musl": "0b93fbd026d8df88010189e4e2f7d300a4f16354a6e4f9b2a81ec4bd072f6797",
    "aarch64-apple-darwin": "18c377cdccb7714c5545d90cf18fcc592b17ae15d5900fe8dab2f8ca9288d6f1",
    "x86_64-pc-windows-msvc.exe": "047a0dbe0148de8fcb6ec18c503a3709b466e80ac8449f14955290f5e8196937",
}
SUPPORTED = (
    current_platform(), {"arm64": "aarch64"}.get(current_arch(), current_arch())
) in {("linux", "x86_64"), ("linux", "aarch64"), ("macosx", "aarch64"), ("windows", "x86_64")}


def run_lua(script, *args):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter unavailable")
    result = subprocess.run(
        [lua, "-", PKG_FILE, *args], input=script, cwd=ROOT,
        capture_output=True, text=True, timeout=15,
    )
    assert result.returncode == 0, result.stdout + result.stderr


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
        assert meta.programs == ["pueue", "pueued"]
        assert set(meta.platforms) == {"linux", "macosx", "windows"}

    @pytest.mark.static
    def test_supported_resources(self):
        run_lua('''
import = function() end
dofile(arg[1])
local expected = {
    linux = { x86_64 = true, aarch64 = true },
    macosx = { aarch64 = true },
    windows = { x86_64 = true },
}
for platform, arches in pairs(expected) do
    local p = assert(package.xpm[platform])
    local version = assert(p.latest.ref)
    local entry = assert(p[version])
    assert(p.source:match("^https://github.com/Nukesor/pueue/releases/download/"))
    for arch, hash in pairs(entry.sha256) do
        assert(arches[arch], "unsupported architecture: " .. platform .. "/" .. arch)
        assert(#hash == 64 and hash:match("^%x+$"))
        arches[arch] = nil
    end
    assert(next(arches) == nil, "missing architecture")
end
assert(package.xpm.windows.deps.runtime[1] == "xim:vcruntime")
assert(package.xpm.linux.deps == nil)
assert(package.xpm.macosx.deps == nil)
''')

    @pytest.mark.static
    @pytest.mark.parametrize("target,digest", TARGETS.items())
    @pytest.mark.parametrize("scenario", ["ok", "bad-hash", "missing-daemon", "lost-daemon"])
    def test_pair_install_requires_verified_daemon(self, target, digest, scenario):
        run_lua('''
import = function() end
dofile(arg[1])
local target, digest, scenario = arg[2], arg[3], arg[4]
local windows = target:match("%.exe$") ~= nil
local suffix = windows and ".exe" or ""
local dir = "/payload"
local src = "/cache/pueue-" .. target
local client, daemon = dir .. "/pueue" .. suffix, dir .. "/pueued" .. suffix
local files = { [src] = true, ["/crt/bin/vcruntime140.dll"] = true }
local executable = {}
pkginfo = {
    install_file = function() return src end,
    install_dir = function() return dir end,
    version = function() return "4.0.5" end,
    dep_install_dir = function(name) assert(name == "xim:vcruntime"); return "/crt" end,
}
fs = { mkdir_p = function() end, files = function() return {"/crt/bin/vcruntime140.dll"} end }
winpath = { native = function(p) return p end }
os.isfile = function(p) return files[p] == true end
os.tryrm = function(p) files[p] = nil end
os.mv = function(a, b) assert(files[a]); files[b] = files[a]; files[a] = nil end
os.cp = function(a, b) files[b .. "/vcruntime140.dll"] = files[a] end
os.iorun = function(cmd)
    local hash = scenario == "bad-hash" and string.rep("0", 64) or digest
    if windows then
        assert(cmd == 'certutil -hashfile "' .. daemon .. '" SHA256')
        return "SHA256 hash of file:\\n" .. hash:upper():gsub("(%x%x)", "%1 ") .. "\\nCertUtil: completed."
    end
    local program = target:match("apple%-darwin$") and "shasum -a 256" or "sha256sum"
    assert(cmd == program .. ' "' .. daemon .. '"')
    return hash .. "  " .. daemon
end
system = { exec = function(cmd)
    if cmd:match("^curl ") then
        assert(cmd:find("https://github.com/Nukesor/pueue/releases/download/v4.0.5/pueued-" .. target, 1, true))
        if scenario ~= "missing-daemon" then files[daemon] = true end
    elseif cmd:match("^chmod ") then
        executable[client], executable[daemon] = true, true
    else
        error("unexpected external command: " .. cmd)
    end
end }
assert(installed() == false)
local ok, message = pcall(install)
if scenario == "bad-hash" then
    assert(not ok and message:find("SHA256 mismatch", 1, true))
    assert(not files[daemon] and not installed())
elseif scenario == "missing-daemon" then
    assert(not ok and message:find("missing daemon", 1, true))
    assert(not installed())
else
    assert(ok, message)
    assert(installed() and files[client] and files[daemon])
    if windows then
        assert(files[dir .. "/vcruntime140.dll"])
        files[dir .. "/vcruntime140.dll"] = nil
        assert(not installed(), "missing CRT must invalidate the payload")
        files[dir .. "/vcruntime140.dll"] = true
    else
        assert(executable[client] and executable[daemon])
    end
    if scenario == "lost-daemon" then
        files[daemon] = nil
        assert(not installed(), "client alone is not an installation")
    end
end
''', target, digest, scenario)


class TestIsolation:
    @pytest.mark.isolation
    def test_subos_compliance(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        source = (ROOT / PKG_FILE).read_text()
        imports = re.findall(r'import\("([^"]+)"\)', source)
        assert all(x.startswith("xim.libxpkg.") or x == "xim.pkgindex.winpath" for x in imports)
        assert not re.search(r'\b(?:path\.|os\.host\(|os\.arch\(|raise\(|systemctl\b)', source)

    @pytest.mark.isolation
    def test_hooks_only_route_both_programs(self):
        run_lua('''
import = function() end
dofile(arg[1])
pkginfo = { install_dir = function() return "/payload" end, version = function() return "4.0.5" end }
local registered, removed = {}, {}
xvm = {
    add = function(name, options)
        assert(name == "pueue" or name == "pueued")
        assert(options.bindir == "/payload")
        registered[name] = options
    end,
    remove = function(name) removed[name] = true end,
}
assert(config())
assert(registered.pueue and registered.pueued)
assert(registered.pueued.binding == "pueue@4.0.5")
assert(uninstall())
assert(removed.pueue and removed.pueued)
''')


class TestIndex:
    @pytest.mark.index
    def test_xim_add(self):
        assert_xim_add_succeeds(PKG_FILE)


@pytest.mark.skipif(not SUPPORTED, reason="No verified official asset for this host")
class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test(PKG, VERSION), timeout=300)


@pytest.mark.skipif(not SUPPORTED, reason="No verified official asset for this host")
class TestVerify:
    @pytest.mark.verify
    @pytest.mark.parametrize("command", ["pueue", "pueued"])
    def test_version_and_shim(self, command):
        assert_xvm_registered(command)
        suffix = ".exe" if os.name == "nt" else ""
        binary = Path(xlings_home()) / "subos" / "current" / "bin" / (command + suffix)
        assert binary.is_file(), f"Missing native command shim: {binary}"
        result = subprocess.run([str(binary), "--version"], capture_output=True, text=True, timeout=15)
        assert result.returncode == 0, result.stdout + result.stderr
        assert re.search(rf"\b{command} \d+\.\d+\.\d+", result.stdout)
