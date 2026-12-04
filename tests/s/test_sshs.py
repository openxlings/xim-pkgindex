"""sshs recipe contracts and safe, local-only executable checks."""
import os
from pathlib import Path
import re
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

PKG_FILE = "pkgs/s/sshs.lua"
VERSION = "4.8.0"


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_metadata(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_valid_xvm_node_kinds(meta)
        assert_config_registers_package_name(meta)
        assert_no_typos(PKG_FILE)
        assert meta.spec == "2"


class TestIsolation:
    @pytest.mark.isolation
    @pytest.mark.parametrize("check", [
        assert_no_exec_xvm,
        assert_no_bashrc_modification,
        assert_no_direct_path_modification,
        assert_no_direct_pkg_manager,
        assert_uses_new_api,
    ])
    def test_isolation(self, check):
        check(PKG_FILE)

    @pytest.mark.isolation
    def test_portable_apis(self, meta):
        assert set(meta.imports) <= {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.system",
            "xim.libxpkg.xvm", "xim.pkgindex.payload", "xim.pkgindex.selfcontain",
        }
        assert not re.search(r"\b(?:path\.|os\.host\(|is_host\(|raise\()", meta.raw_content)


class TestIndex:
    @pytest.mark.index
    def test_registration(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test("sshs"), timeout=180)


def _executable():
    namespace = under_test("sshs").split(":", 1)[0]
    version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
    name = "sshs.exe" if os.name == "nt" else "sshs"
    executable = Path(xlings_home()) / "data" / "xpkgs" / f"{namespace}-x-sshs" / version / "bin" / name
    assert executable.is_file(), f"Missing sshs payload: {executable}"
    assert os.access(executable, os.X_OK), f"sshs is not executable: {executable}"
    if os.name == "nt":
        assert executable.with_name("vcruntime140.dll").is_file()
    return executable


class TestVerify:
    @pytest.mark.verify
    def test_version_and_help(self):
        executable = _executable()
        version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        result = subprocess.run([str(executable), "--version"], capture_output=True, text=True, timeout=10)
        assert result.returncode == 0, result.stderr
        assert result.stdout.strip() == f"sshs {version}"
        help_result = subprocess.run([str(executable), "--help"], capture_output=True, text=True, timeout=10)
        assert help_result.returncode == 0, help_result.stderr
        assert "--config" in help_result.stdout
        assert "--search" in help_result.stdout

    @pytest.mark.verify
    def test_missing_explicit_config_is_reported(self, tmp_path):
        missing = tmp_path / "missing-ssh-config"
        result = subprocess.run(
            [str(_executable()), "--config", str(missing)],
            capture_output=True, text=True, timeout=10,
        )
        assert result.returncode != 0
        assert "missing-ssh-config" in result.stderr
        assert not missing.exists()

    @pytest.mark.verify
    def test_registered_shim_runs(self):
        name = "sshs.exe" if os.name == "nt" else "sshs"
        root = Path(xlings_home()) / "subos"
        shim = next((root / subos / "bin" / name for subos in ("current", "default")
                     if (root / subos / "bin" / name).is_file()), None)
        assert shim is not None, f"Missing sshs shim beneath {root}"
        result = subprocess.run([str(shim), "--version"], capture_output=True, text=True, timeout=10)
        assert result.returncode == 0, result.stderr
        assert result.stdout.strip() == f"sshs {os.environ.get('XLINGS_TEST_VERSION', VERSION)}"
