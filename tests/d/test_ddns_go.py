"""ddns-go: isolated install and offline password/configuration functionality."""
import os
from pathlib import Path
import re
import shutil
import subprocess

import pytest

from tests.lib.assertions import (
    assert_config_registers_package_name,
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
    assert_xvm_registered,
)
from tests.lib.platform_utils import under_test, xlings_home, xpkgs_dir
from tests.lib.xpkg_parser import parse_xpkg

PKG = "ddns-go"
PKG_FILE = "pkgs/d/ddns-go.lua"
VERSION = "6.18.0"
REPO = Path(__file__).resolve().parents[2]


def _run_xlings(*args):
    suffix = ".exe" if os.name == "nt" else ""
    binary = Path(xlings_home()) / "bin" / ("xlings" + suffix)
    command = str(binary) if binary.is_file() else shutil.which("xlings")
    assert command, "xlings is required"
    result = subprocess.run(
        [command, *args], capture_output=True, text=True, encoding="utf-8",
        errors="replace", timeout=180,
    )
    output = result.stdout + result.stderr
    assert result.returncode == 0 and "[error]" not in output.lower(), output
    return output


def _shim():
    home = Path(xlings_home()) / "subos"
    bindir = home / os.environ.get("XLINGS_TEST_SUBOS", "current") / "bin"
    if not bindir.is_dir():
        bindir = home / "default" / "bin"
    shim = bindir / ("ddns-go.exe" if os.name == "nt" else "ddns-go")
    assert shim.is_file(), f"Missing ddns-go shim: {shim}"
    return shim


def _run(*args, cwd):
    # All invocations exit before daemon/service/DNS startup; HOME is disposable.
    env = os.environ.copy()
    env.update(HOME=str(cwd), USERPROFILE=str(cwd), XDG_CONFIG_HOME=str(cwd))
    result = subprocess.run(
        [str(_shim()), *args], cwd=cwd, env=env, capture_output=True,
        text=True, encoding="utf-8", errors="replace", timeout=20,
    )
    assert result.returncode == 0, result.stdout + result.stderr
    return result.stdout + result.stderr


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_required_fields(self, meta):
        assert_required_fields(meta)

    @pytest.mark.static
    def test_valid_spec(self, meta):
        assert_valid_spec(meta)

    @pytest.mark.static
    def test_valid_type(self, meta):
        assert_valid_type(meta)

    @pytest.mark.static
    def test_no_typos(self):
        assert_no_typos(PKG_FILE)

    @pytest.mark.static
    def test_config_registers_package_name(self, meta):
        assert_config_registers_package_name(meta)

    @pytest.mark.static
    def test_valid_xvm_node_kinds(self, meta):
        assert_valid_xvm_node_kinds(meta)


class TestIsolation:
    @pytest.mark.isolation
    def test_no_exec_xvm(self):
        assert_no_exec_xvm(PKG_FILE)

    @pytest.mark.isolation
    def test_no_bashrc(self):
        assert_no_bashrc_modification(PKG_FILE)

    @pytest.mark.isolation
    def test_no_path_modification(self):
        assert_no_direct_path_modification(PKG_FILE)

    @pytest.mark.isolation
    def test_new_api(self):
        assert_uses_new_api(PKG_FILE)

    @pytest.mark.isolation
    def test_no_host_package_manager(self):
        assert_no_direct_pkg_manager(PKG_FILE)


class TestIndex:
    @pytest.mark.index
    def test_xim_add(self):
        _run_xlings("config", "--add-xpkg", str(REPO / PKG_FILE), "--agent")


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        _run_xlings("install", under_test(PKG), "--yes", "--agent")


class TestVerify:
    @pytest.mark.verify
    def test_version(self, tmp_path):
        expected = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        assert _run("-v", cwd=tmp_path).strip() == "v" + expected

    @pytest.mark.verify
    def test_payload(self):
        version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        roots = list(Path(xpkgs_dir()).glob(f"*-x-ddns-go/{version}"))
        exe = "ddns-go.exe" if os.name == "nt" else "ddns-go"
        required = (exe, "LICENSE", "README.md", "README_EN.md")
        assert any(all((root / name).is_file() for name in required)
                   for root in roots), f"Incomplete ddns-go payload: {roots}"

    @pytest.mark.verify
    def test_xvm_registered(self):
        assert_xvm_registered(PKG)

    @pytest.mark.verify
    def test_password_reset_preserves_configuration(self, tmp_path):
        config = tmp_path / "offline.yaml"
        config.write_text(
            "dnsconf: []\nuser:\n  username: offline-test\n"
            "  password: old-password\nnotallowwanaccess: true\nlang: en\n",
            encoding="utf-8",
        )
        password = "Test-Only!p4ssW0rd-2026"
        _run("-c", str(config), "-resetPassword", password, cwd=tmp_path)
        saved = config.read_text(encoding="utf-8")
        assert "username: offline-test" in saved
        assert "dnsconf: []" in saved
        assert "notallowwanaccess: true" in saved
        assert "lang: en" in saved
        assert password not in saved and "old-password" not in saved
        assert re.search(r"password: ['\"]?\$2[aby]\$\d\d\$[./A-Za-z0-9]{53}", saved), saved
        # Weak passwords must not overwrite the already usable configuration.
        _run("-c", str(config), "-resetPassword", "a", cwd=tmp_path)
        assert config.read_text(encoding="utf-8") == saved
        assert not (tmp_path / ".ddns_go_config.yaml").exists()
