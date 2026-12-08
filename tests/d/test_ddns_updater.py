"""Official raw executables, isolated installation and offline configuration validation."""
import os
from pathlib import Path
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
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "ddns-updater"
PKG_FILE = "pkgs/d/ddns-updater.lua"
REPO = Path(__file__).resolve().parents[2]
VERSION = os.environ.get("XLINGS_TEST_VERSION", "2.10.0")
EXE = PKG + (".exe" if os.name == "nt" else "")


def _xlings(*args):
    binary = Path(xlings_home()) / "bin" / ("xlings.exe" if os.name == "nt" else "xlings")
    command = str(binary) if binary.is_file() else shutil.which("xlings")
    assert command, "xlings is required"
    result = subprocess.run([command, *args], capture_output=True, text=True,
                            encoding="utf-8", errors="replace", timeout=180)
    output = result.stdout + result.stderr
    assert result.returncode == 0 and "[error]" not in output.lower(), output
    return output


def _shim():
    base = Path(xlings_home()) / "subos"
    subos = os.environ.get("XLINGS_TEST_SUBOS", "current")
    bindir = base / subos / "bin"
    if subos == "current" and not bindir.is_dir():
        bindir = base / "default" / "bin"
    binary = bindir / EXE
    assert binary.is_file(), f"Missing installed shim: {binary}"
    return binary


class TestStatic:
    @pytest.mark.static
    def test_metadata(self):
        meta = parse_xpkg(PKG_FILE)
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_no_typos(PKG_FILE)
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)


class TestIsolation:
    @pytest.mark.isolation
    def test_isolation(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)


class TestIndex:
    @pytest.mark.index
    def test_register(self):
        _xlings("config", "--add-xpkg", str(REPO / PKG_FILE), "--agent")


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install_raw_payload(self):
        _xlings("install", under_test(PKG, VERSION), "--yes", "--agent")
        namespace = under_test(PKG).split(":", 1)[0]
        payload = Path(xlings_home()) / "data" / "xpkgs" / f"{namespace}-x-{PKG}" / VERSION / EXE
        assert payload.is_file(), f"Missing renamed raw executable: {payload}"
        assert os.access(payload, os.X_OK), f"Payload is not executable: {payload}"
        assert _shim().is_file()


class TestVerify:
    @pytest.mark.verify
    @pytest.mark.parametrize("flag", ["version", "-version", "--version"])
    def test_version_is_side_effect_free(self, flag, tmp_path):
        # Upstream has no help mode: unrecognised flags start the updater.
        result = subprocess.run([str(_shim()), flag], cwd=tmp_path, text=True,
                                capture_output=True, encoding="utf-8", timeout=10)
        assert result.returncode == 0, result.stdout + result.stderr
        assert result.stdout.strip() == VERSION
        assert not list(tmp_path.iterdir()), "Version probe created updater state"

    @pytest.mark.verify
    def test_unknown_dns_provider_rejected_offline(self, tmp_path):
        # Provider parsing precedes all IP/DNS lookups and service startup.
        # No credentials or running server are needed to validate this failure.
        env = os.environ.copy()
        env.update({
            "CONFIG": '{"settings":[{"provider":"not-a-provider","domain":"example.com"}]}',
            "CONFIG_FILEPATH": str(tmp_path / "config.json"),
            "DATADIR": str(tmp_path),
        })
        result = subprocess.run([str(_shim())], cwd=tmp_path, env=env, text=True,
                                capture_output=True, encoding="utf-8", errors="replace", timeout=15)
        output = result.stdout + result.stderr
        assert result.returncode == 1, output
        assert "unknown provider: not-a-provider" in output
        assert not list(tmp_path.iterdir()), "Invalid provider wrote updater state"
