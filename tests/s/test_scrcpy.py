"""Package metadata, isolation and portable-runtime checks for scrcpy."""
import os
from pathlib import Path
import shutil
import subprocess

import pytest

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
    assert_valid_xvm_node_kinds,
    assert_xim_add_succeeds,
    assert_xvm_registered,
)
from tests.lib.platform_utils import current_platform, under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "scrcpy"
PKG_FILE = "pkgs/s/scrcpy.lua"
ROOT = Path(__file__).resolve().parents[2]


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
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)

    @pytest.mark.static
    @pytest.mark.parametrize("windows", [False, True])
    def test_incomplete_portable_runtime_is_not_installed(self, tmp_path, windows):
        """The client alone cannot mirror a device without its server and adb."""
        lua = shutil.which("lua5.4") or shutil.which("lua")
        if not lua:
            pytest.skip("Lua interpreter is not installed")
        files = ["scrcpy-server", "scrcpy.png", "disconnected.png"]
        if windows:
            files += ["scrcpy.exe", "adb.exe", "AdbWinApi.dll", "AdbWinUsbApi.dll",
                      "SDL3.dll", "avcodec-63.dll", "avformat-63.dll", "avutil-61.dll",
                      "swresample-7.dll", "libusb-1.0.dll"]
        else:
            files += ["scrcpy", "adb"]
        for name in files:
            (tmp_path / name).write_bytes(b"payload")
        script = r'''
local root, dir, missing = arg[1], arg[2], arg[3]
function import() end
pkginfo = { install_dir = function() return dir end }
os.isfile = function(p)
    local f = io.open(p, "rb")
    if f then f:close(); return true end
    return false
end
payload = dofile(root .. "/libs/payload.lua")
dofile(root .. "/pkgs/s/scrcpy.lua")
assert(installed(), "complete portable payload must be usable")
assert(os.remove(dir .. "/" .. missing))
assert(not installed(), "incomplete portable payload must be reinstalled")
'''
        # Exercise each runtime component independently, restoring it afterwards.
        for missing in files:
            result = subprocess.run(
                [lua, "-", str(ROOT), str(tmp_path), missing],
                input=script, text=True, capture_output=True, timeout=10,
            )
            assert result.returncode == 0, result.stdout + result.stderr
            (tmp_path / missing).write_bytes(b"payload")


class TestIsolation:
    @pytest.mark.isolation
    def test_subos_isolation(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)


class TestIndex:
    @pytest.mark.index
    def test_registration(self, tmp_path, monkeypatch):
        monkeypatch.setenv("XLINGS_HOME", str(tmp_path / "xlings"))
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test(PKG))
        assert_xvm_registered(PKG)
        subos = os.environ.get("XLINGS_TEST_SUBOS", "current")
        command = "scrcpy.exe" if current_platform() == "windows" else PKG
        shim = Path(xlings_home()) / "subos" / subos / "bin" / command
        assert shim.is_file(), f"Missing xvm shim: {shim}"
        result = subprocess.run(
            [str(shim), "--version"], capture_output=True, text=True, timeout=30,
        )
        output = result.stdout + result.stderr
        assert result.returncode == 0, output
        assert "scrcpy " in output


class TestVerify:
    @pytest.mark.verify
    def test_version(self):
        assert_command_output("scrcpy --version", "scrcpy ")

    @pytest.mark.verify
    def test_help(self):
        assert_command_output("scrcpy --help", "--no-audio")
