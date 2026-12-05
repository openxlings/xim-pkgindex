"""gsudo portable: universal payload integrity and non-elevating Windows smoke tests."""
import os
from pathlib import Path
import re
import shutil
import struct
import subprocess

import pytest

from tests.lib.assertions import (
    assert_required_fields, assert_valid_spec, assert_valid_type,
    assert_no_typos, assert_no_exec_xvm, assert_no_bashrc_modification,
    assert_no_direct_path_modification, assert_no_direct_pkg_manager,
    assert_uses_new_api, assert_xim_add_succeeds, assert_install_succeeds,
)
from tests.lib.platform_utils import skip_if_not, under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG_FILE = "pkgs/g/gsudo.lua"
ROOT = Path(__file__).resolve().parents[2]


def run_lua(script):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter unavailable")
    result = subprocess.run([lua, "-", str(ROOT / PKG_FILE)], input=script,
                            text=True, capture_output=True, timeout=10)
    assert result.returncode == 0, result.stdout + result.stderr


class TestStatic:
    @pytest.mark.static
    def test_metadata(self):
        meta = parse_xpkg(PKG_FILE)
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_no_typos(PKG_FILE)
        assert meta.spec == "2"
        assert meta.programs == ["gsudo"]
        assert set(meta.platforms) == {"windows"}

    @pytest.mark.static
    def test_native_arch_routing_and_payload_completeness(self):
        run_lua(r'''
function import() end
local env, registered, removed = {}, nil, nil
os.getenv = function(k) return env[k] end
pkginfo = { install_dir = function() return "C:/payload" end }
xvm = {
    add = function(name, opt) assert(name == "gsudo"); registered = opt.bindir end,
    remove = function(name) removed = name end,
}
local required
payload = {
    unpack = function() end,
    require = function(files) required = files; return true end,
    present = function(files)
        for _, f in ipairs(files) do if f == missing then return false end end
        return true
    end,
}
dofile(arg[1])
assert(#package.archs == 2)
local v = package.xpm.windows[package.xpm.windows.latest.ref]
for _, arch in ipairs(package.archs) do assert(v.sha256[arch]:match("^%x+$") and #v.sha256[arch] == 64) end
assert(install())
assert(#required == 12 and installed())
for _, f in ipairs(required) do missing = f; assert(not installed(), f) end
missing = nil
assert(installed())
for _, case in ipairs({
    {"AMD64", nil, "x64"}, {"ARM64", nil, "arm64"},
    {"x86", "ARM64", "arm64"}, {"x86", "AMD64", "x64"},
}) do
    env.PROCESSOR_ARCHITECTURE, env.PROCESSOR_ARCHITEW6432 = case[1], case[2]
    assert(config())
    assert(registered == "C:/payload/" .. case[3], registered)
end
for _, arch in ipairs({"x86", "riscv64", ""}) do
    env.PROCESSOR_ARCHITECTURE, env.PROCESSOR_ARCHITEW6432 = arch, nil
    assert(not pcall(config), arch)
end
assert(uninstall() and removed == "gsudo")
''')


class TestIsolation:
    @pytest.mark.isolation
    def test_portable_only(self):
        for check in (assert_no_exec_xvm, assert_no_bashrc_modification,
                      assert_no_direct_path_modification, assert_no_direct_pkg_manager,
                      assert_uses_new_api):
            check(PKG_FILE)
        meta = parse_xpkg(PKG_FILE)
        assert set(meta.imports) == {"xim.libxpkg.pkginfo", "xim.libxpkg.xvm", "xim.pkgindex.payload"}
        assert not re.search(r"\b(?:path\.|os\.host\(|os\.arch\(|raise\()", re.sub(r"--[^\n]*", "", meta.raw_content))


class TestIndex:
    @pytest.mark.index
    def test_register(self):
        assert_xim_add_succeeds(PKG_FILE)


@skip_if_not("windows")
class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test("gsudo"))


@skip_if_not("windows")
class TestVerify:
    @pytest.mark.verify
    def test_native_payload_and_nonprivileged_commands(self):
        home = Path(xlings_home())
        stores = list((home / "data" / "xpkgs").glob("*-x-gsudo/*/x64/gsudo.exe"))
        assert stores, "gsudo payload is missing"
        for exe in stores:
            root = exe.parents[1]
            for arch, machine in (("x64", 0x8664), ("arm64", 0xAA64)):
                binary = (root / arch / "gsudo.exe").read_bytes()
                assert binary[:2] == b"MZ"
                offset = struct.unpack_from("<I", binary, 0x3C)[0]
                assert binary[offset:offset + 4] == b"PE\0\0"
                assert struct.unpack_from("<H", binary, offset + 4)[0] == machine
                for name in ("gsudoModule.psd1", "gsudoModule.psm1", "Invoke-gsudo.ps1", "Invoke-ElevatedCommand.ps1"):
                    assert (root / arch / name).is_file(), name
        subos = os.environ.get("XLINGS_TEST_SUBOS", "default")
        shim = home / "subos" / subos / "bin" / "gsudo.exe"
        assert shim.is_file(), f"Missing isolated shim: {shim}"
        # These parse as HelpCommand / ShowVersionHelpCommand, never RunCommand.
        # Never call gsudo without arguments, elevate a process, or enable cache.
        for arg, expected in (("--version", "2.6.1"), ("--help", "Usage")):
            result = subprocess.run([str(shim), arg], capture_output=True, text=True, timeout=15)
            output = result.stdout + result.stderr
            assert result.returncode == 0, output
            assert expected.lower() in output.lower(), output
