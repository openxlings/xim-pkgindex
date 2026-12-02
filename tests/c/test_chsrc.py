"""chsrc CLI: registration, portable raw binaries, and read-only commands only."""
import os
from pathlib import Path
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
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG_FILE = "pkgs/c/chsrc.lua"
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
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)
        assert_no_typos(PKG_FILE)

    @pytest.mark.static
    @pytest.mark.parametrize("windows", [False, True])
    @pytest.mark.parametrize("missing", [False, True])
    def test_raw_binary_landing(self, tmp_path, windows, missing):
        """A raw download must land under the CLI name; missing downloads fail."""
        lua = shutil.which("lua5.4") or shutil.which("lua")
        if not lua:
            pytest.skip("Lua interpreter unavailable")
        source = tmp_path / ("chsrc-arm64-windows.exe" if windows else "chsrc-aarch64-linux")
        target = tmp_path / "install"
        target.mkdir()
        if not missing:
            source.write_bytes(b"upstream binary")
        script = r'''
local recipe, source, target, missing = arg[1], arg[2], arg[3], arg[4] == "true"
function import(name)
    if name == "xim.pkgindex.payload" then
        payload = dofile(arg[5])
    end
end
pkginfo = { install_file = function() return source end,
            install_dir = function() return target end, name = function() return "chsrc" end }
fs = { mkdir_p = function() end }
os.isfile = function(p) local f = io.open(p, "rb"); if f then f:close(); return true end; return false end
os.mv = function(a, b) assert(os.rename(a, b)) end
system = { exec = function(cmd) assert(os.execute(cmd)) end }
dofile(recipe)
assert(not installed(), "empty directory reported as installed")
local ok, err = pcall(install)
if missing then
    assert(not ok and tostring(err):find(source, 1, true), tostring(err))
    assert(not installed())
else
    assert(ok, err)
    assert(installed(), "landed binary not detected")
end
'''
        proc = subprocess.run(
            [lua, "-", str(ROOT / PKG_FILE), str(source), str(target),
             str(missing).lower(), str(ROOT / "libs/payload.lua")],
            input=script, text=True, capture_output=True, timeout=10,
        )
        assert proc.returncode == 0, proc.stdout + proc.stderr
        if not missing:
            landed = target / ("chsrc.exe" if windows else "chsrc")
            assert landed.read_bytes() == b"upstream binary"
            if not windows and os.name != "nt":
                assert os.access(landed, os.X_OK)


class TestIsolation:
    @pytest.mark.isolation
    def test_isolation(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)


class TestIndex:
    @pytest.mark.index
    def test_registration(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        version = os.environ.get("XLINGS_TEST_VERSION", "0.2.7")
        assert_install_succeeds(under_test("chsrc", version), timeout=120)


class TestVerify:
    @pytest.mark.verify
    @pytest.mark.parametrize("args,expected", [
        (["--version"], "chsrc v"),
        (["--help"], "RubyMetric/chsrc"),
        (["list", "mirror"], "https://mirrors.tuna.tsinghua.edu.cn/"),
        (["list", "lang"], "python"),
    ])
    def test_read_only_commands(self, args, expected):
        suffix = ".exe" if os.name == "nt" else ""
        subos = os.environ.get("XLINGS_TEST_SUBOS")
        names = [subos] if subos else ["current", "default"]
        candidates = [Path(xlings_home()) / "subos" / name / "bin" / ("chsrc" + suffix)
                      for name in names]
        shim = next((p for p in candidates if p.is_file()), None)
        assert shim is not None, f"chsrc shim not found: {candidates}"
        proc = subprocess.run([str(shim), *args], capture_output=True, text=True,
                              encoding="utf-8", errors="replace", timeout=15)
        output = proc.stdout + proc.stderr
        assert proc.returncode == 0, output
        assert expected in output, output
        if args == ["--version"]:
            assert "v" + os.environ.get("XLINGS_TEST_VERSION", "0.2.7") in output
