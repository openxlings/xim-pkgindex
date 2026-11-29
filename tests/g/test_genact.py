"""Tests for the genact package."""
import os
from pathlib import Path
import re
import subprocess

import pytest

from tests.lib.xpkg_parser import parse_xpkg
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
    assert_xvm_registered,
    assert_xvm_shim_exists,
)
from tests.lib.platform_utils import under_test, xlings_home

PKG = "genact"
PKG_FILE = "pkgs/g/genact.lua"
VERSION = "1.6.0"
REPO = Path(__file__).resolve().parents[2]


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
        assert_valid_xvm_node_kinds(meta)
        assert_config_registers_package_name(meta)
        assert_no_typos(PKG_FILE)
        for platform in ("linux", "windows"):
            assert_platform_supported(meta, platform)

class TestIsolation:
    @pytest.mark.isolation
    def test_subos_compliance(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        source = (REPO / PKG_FILE).read_text(encoding="utf-8")
        assert not re.search(r"\b(?:path\.|is_host\(|os\.host\(|raise\()", source)
        assert set(re.findall(r'import\("([^"]+)"\)', source)) <= {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.system", "xim.libxpkg.xvm",
        }


class TestIndex:
    @pytest.mark.index
    def test_xim_add(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test(PKG, VERSION), timeout=180)


class TestVerify:
    @pytest.fixture
    def shim(self):
        suffix = ".exe" if os.name == "nt" else ""
        base = Path(xlings_home()) / "subos"
        subos = os.environ.get("XLINGS_TEST_SUBOS")
        if not subos:
            subos = "current" if (base / "current").exists() else "default"
        path = base / subos / "bin" / (PKG + suffix)
        assert path.is_file(), f"missing genact shim: {path}"
        return path

    @pytest.mark.verify
    def test_list_modules(self, shim):
        result = subprocess.run(
            [str(shim), "--list-modules"], capture_output=True, text=True,
            timeout=15, check=True,
        )
        assert "cargo" in result.stdout
        assert "uv" in result.stdout

    @pytest.mark.verify
    def test_limited_module_exits(self, shim):
        result = subprocess.run(
            [str(shim), "--modules", "cargo", "--exit-after-time", "1s",
             "--instant-print-lines", "1"], capture_output=True, text=True,
            timeout=15, check=True,
        )
        assert result.stdout.strip(), "cargo module must emit activity before exiting"

    @pytest.mark.verify
    def test_xvm_registered(self):
        assert_xvm_registered(PKG)
        assert_xvm_shim_exists(PKG)

    @pytest.mark.verify
    @pytest.mark.skipif(os.name != "nt", reason="Windows CRT check")
    def test_windows_crt_is_app_local(self):
        version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        namespace = "local-x-genact" if under_test(PKG).startswith("local:") else "xim-x-genact"
        payload = Path(xlings_home()) / "data" / "xpkgs" / namespace / version
        assert (payload / "genact.exe").is_file()
        assert (payload / "vcruntime140.dll").is_file()
