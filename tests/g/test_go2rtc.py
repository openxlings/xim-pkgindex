"""Portable go2rtc installation and non-listening CLI verification."""
import os
from pathlib import Path
import shutil
import subprocess

import pytest
from tests.lib.xpkg_parser import parse_xpkg
from tests.lib.assertions import (
    assert_required_fields, assert_valid_spec, assert_valid_type,
    assert_no_typos, assert_config_registers_package_name,
    assert_valid_xvm_node_kinds, assert_no_exec_xvm,
    assert_no_bashrc_modification, assert_no_direct_path_modification,
    assert_uses_new_api, assert_no_direct_pkg_manager,
)
from tests.lib.platform_utils import under_test, xlings_home

PKG = "go2rtc"
PKG_FILE = "pkgs/g/go2rtc.lua"
ROOT = Path(__file__).resolve().parents[2]


def run_xlings(*args):
    suffix = ".exe" if os.name == "nt" else ""
    native = Path(xlings_home()) / "bin" / ("xlings" + suffix)
    binary = str(native) if native.is_file() else shutil.which("xlings")
    assert binary, "xlings is required"
    result = subprocess.run(
        [binary, *args, "--agent"], capture_output=True, text=True,
        encoding="utf-8", errors="replace", timeout=180,
    )
    output = result.stdout + result.stderr
    assert result.returncode == 0, output
    assert "[error]" not in output.lower(), output
    return output


def executable():
    suffix = ".exe" if os.name == "nt" else ""
    base = Path(xlings_home()) / "subos"
    for scope in ("current", "default"):
        shim = base / scope / "bin" / (PKG + suffix)
        if shim.is_file():
            return shim
    # Native xlings records the route in .xlings.json; older isolated homes
    # do not materialize a physical shim until the xvm client is activated.
    for candidate in (Path(xlings_home()) / "data" / "xpkgs").glob(
            "*-x-go2rtc/*/go2rtc*" + suffix):
        if candidate.is_file() and (candidate.name == "go2rtc" + suffix
                                    or candidate.name.startswith("go2rtc_")):
            return candidate
    pytest.fail("go2rtc payload or shim is missing")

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
    def test_lua_syntax(self):
        lua = shutil.which("lua5.4") or shutil.which("lua")
        if not lua:
            pytest.skip("Lua interpreter is unavailable")
        result = subprocess.run(
            [lua, "-e", "assert(load(io.stdin:read('*a')))"],
            cwd=ROOT, input=Path(PKG_FILE).read_text(),
            capture_output=True, text=True,
        )
        assert result.returncode == 0, result.stderr


class TestIndex:
    @pytest.mark.index
    def test_registration(self):
        run_xlings("config", "--add-xpkg", str(ROOT / PKG_FILE))


class TestIsolation:
    @pytest.mark.isolation
    def test_isolation(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        local_recipe = Path(xlings_home()) / "data" / "xim-pkgindex-local" / PKG_FILE
        local_recipe.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(ROOT / PKG_FILE, local_recipe)
        run_xlings("config", "--add-xpkg", str(ROOT / PKG_FILE))
        primary_index = Path(xlings_home()) / "data" / "xim-pkgindex"
        shutil.copytree(ROOT / "libs", primary_index / "libs", dirs_exist_ok=True)
        local_index = Path(xlings_home()) / "data" / "xim-pkgindex-local"
        shutil.copytree(ROOT / "libs", local_index / "libs", dirs_exist_ok=True)
        run_xlings("install", under_test(PKG), "--yes")
        assert executable().is_file()


class TestVerify:
    @pytest.mark.verify
    @pytest.mark.parametrize("flag,expected", [
        ("--version", "go2rtc version"),
        ("--help", "Usage of go2rtc:"),
    ])
    def test_cli_without_config_or_ffmpeg(self, flag, expected, tmp_path):
        shim = executable()
        env = os.environ.copy()
        # Neither CLI path needs FFmpeg; limiting PATH also catches an accidental
        # wrapper dependency. Both flags exit before application/server startup.
        env["PATH"] = str(shim.parent)
        result = subprocess.run(
            [str(shim), flag], cwd=tmp_path, env=env, capture_output=True,
            text=True, encoding="utf-8", errors="replace", timeout=10,
        )
        output = result.stdout + result.stderr
        assert result.returncode == 0, output
        assert expected in output, output
        assert not (tmp_path / "go2rtc.yaml").exists()
