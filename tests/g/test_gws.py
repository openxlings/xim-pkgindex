"""Google Workspace CLI metadata, isolation and credential-free CLI checks."""
import os
from pathlib import Path
import re
import subprocess
import tempfile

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
    assert_uninstall_succeeds,
    assert_uses_new_api,
    assert_valid_spec,
    assert_valid_type,
    assert_valid_xvm_node_kinds,
    assert_xim_add_succeeds,
    assert_xvm_registered,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "gws"
PKG_FILE = "pkgs/g/gws.lua"
VERSION = "0.22.5"


def _shim():
    base = Path(xlings_home()) / "subos"
    subos = os.environ.get("XLINGS_TEST_SUBOS")
    if not subos:
        subos = "current" if (base / "current").is_dir() else "default"
    return base / subos / "bin" / ("gws.exe" if os.name == "nt" else "gws")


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


class TestIsolation:
    @pytest.mark.isolation
    def test_isolation(self, meta):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        assert all(module.startswith(("xim.libxpkg.", "xim.pkgindex.")) for module in meta.imports)
        assert not re.search(r"\b(?:path\.|is_host\(|os\.host\(|try\s*\{|raise\()", meta.raw_content)


class TestIndex:
    @pytest.mark.index
    def test_register(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test(PKG, VERSION))
        assert _shim().is_file(), "The installed command must have a real shim"


class TestVerify:
    @pytest.mark.verify
    def test_version(self):
        result = subprocess.run(
            [str(_shim()), "--version"], capture_output=True, text=True,
            encoding="utf-8", check=True, timeout=15,
        )
        expected = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        assert f"gws {expected}" in result.stdout

    @pytest.mark.verify
    def test_registered(self):
        assert_xvm_registered(PKG)

    @pytest.mark.verify
    def test_help_without_credentials(self):
        with tempfile.TemporaryDirectory() as tmp:
            env = {key: value for key, value in os.environ.items()
                   if not key.startswith("GOOGLE_WORKSPACE_")}
            env["GOOGLE_WORKSPACE_CLI_CONFIG_DIR"] = tmp
            result = subprocess.run(
                [str(_shim()), "--help"], capture_output=True, text=True,
                encoding="utf-8", env=env, check=True, timeout=15,
            )
            assert "gws schema <service.resource.method>" in result.stdout
            for service in ("drive", "sheets", "gmail", "calendar"):
                assert service in result.stdout
            assert not list(Path(tmp).iterdir()), "Help must not create credentials or configuration"


class TestUninstall:
    @pytest.mark.lifecycle
    def test_remove(self):
        assert_uninstall_succeeds(under_test(PKG, VERSION))
        shim = _shim()
        assert not shim.exists() and not shim.is_symlink(), f"Leftover gws shim: {shim}"
