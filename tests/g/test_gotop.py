"""Metadata, isolation and real CLI smoke tests for the xxxserxxx gotop fork."""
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
)
from tests.lib.platform_utils import under_test, xlings_home

PKG = "gotop"
PKG_FILE = "pkgs/g/gotop.lua"
VERSION = "4.2.0"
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
        for platform in ("linux", "macosx", "windows"):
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
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.xvm",
            "xim.pkgindex.payload", "xim.pkgindex.shell",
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
        assert path.is_file(), f"missing gotop shim: {path}"
        return path

    def run_gotop(self, shim, tmp_path, *args):
        env = dict(os.environ, HOME=str(tmp_path), USERPROFILE=str(tmp_path),
                   XDG_CONFIG_HOME=str(tmp_path / "config"),
                   XDG_CACHE_HOME=str(tmp_path / "cache"))
        result = subprocess.run(
            [str(shim), *args], cwd=tmp_path, env=env,
            capture_output=True, text=True, timeout=15, check=True,
        )
        return result.stdout + result.stderr

    @pytest.mark.verify
    def test_version(self, shim, tmp_path):
        assert f"gotop v{VERSION}" in self.run_gotop(shim, tmp_path, "--version")

    @pytest.mark.verify
    def test_help(self, shim, tmp_path):
        output = self.run_gotop(shim, tmp_path, "--help")
        assert "graphical activity monitor" in output
        assert "--layout" in output

    @pytest.mark.verify
    def test_builtin_layouts(self, shim, tmp_path):
        output = self.run_gotop(shim, tmp_path, "--list=layouts")
        assert "Built-in layouts:" in output
        assert {"default", "minimal", "battery", "kitchensink"} <= set(output.split())

    @pytest.mark.verify
    def test_builtin_colorschemes(self, shim, tmp_path):
        output = self.run_gotop(shim, tmp_path, "--list=colorschemes")
        assert "Built-in colorschemes:" in output
        assert {"default", "solarized", "monokai", "nord"} <= set(output.split())
