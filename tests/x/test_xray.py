"""Xray CLI packaging and offline routing-config validation (no server started)."""
import json
import os
from pathlib import Path
import re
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

PKG = "xray"
VERSION = "26.11.9"
PKG_FILE = "pkgs/x/xray.lua"
ROOT = Path(__file__).resolve().parents[2]


def _xlings(*args):
    result = subprocess.run(
        ["xlings", *args, "--agent"], capture_output=True, text=True, timeout=180,
    )
    assert result.returncode == 0, result.stdout + result.stderr
    assert not re.search(r"\[error\]|failed:", result.stdout + result.stderr, re.I)
    return result.stdout + result.stderr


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
        assert meta.name == PKG
        assert meta.spec == "2"
        assert meta.programs == [PKG]
        assert set(meta.platforms) == {"linux", "macosx", "windows"}
        assert meta.has_installed


class TestIsolation:
    @pytest.mark.isolation
    @pytest.mark.parametrize("check", [
        assert_no_exec_xvm, assert_no_bashrc_modification,
        assert_no_direct_path_modification, assert_uses_new_api,
        assert_no_direct_pkg_manager,
    ])
    def test_isolation(self, check):
        check(PKG_FILE)

    @pytest.mark.isolation
    def test_portable_hooks(self, meta):
        assert set(meta.imports) <= {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.xvm",
            "xim.pkgindex.payload", "xim.pkgindex.shell",
        }
        assert not re.search(r"\b(?:path\.|is_host\(|os\.host\(|raise\()", meta.raw_content)


class TestIndex:
    @pytest.mark.index
    def test_registration(self):
        _xlings("config", "--add-xpkg", str(ROOT / PKG_FILE))
        assert PKG in _xlings("search", PKG)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        _xlings("install", under_test(PKG, VERSION), "--yes")


@pytest.fixture
def shim():
    suffix = ".exe" if os.name == "nt" else ""
    subos = os.environ.get("XLINGS_TEST_SUBOS", "current")
    path = Path(xlings_home()) / "subos" / subos / "bin" / (PKG + suffix)
    assert path.is_file(), f"Missing xvm shim: {path}"
    return path


class TestVerify:
    @pytest.mark.verify
    def test_version(self, shim):
        result = subprocess.run([str(shim), "version"], capture_output=True, text=True, timeout=15)
        assert result.returncode == 0, result.stdout + result.stderr
        assert f"Xray {VERSION}" in result.stdout

    @pytest.mark.verify
    def test_payload(self):
        namespace = under_test(PKG).split(":")[0]
        root = Path(xlings_home()) / "data" / "xpkgs" / f"{namespace}-x-{PKG}" / VERSION
        files = ["LICENSE", "README.md", "geoip.dat", "geosite.dat"]
        if os.name == "nt":
            files += ["xray.exe", "wintun.dll", "LICENSE-Wintun", "xray_no_window.cmd",
                      "xray_no_window.ps1", "xray_no_window.vbs"]
        else:
            files += ["xray"]
        for name in files:
            assert (root / name).is_file(), f"Missing payload: {root / name}"
            assert (root / name).stat().st_size > 0

    @pytest.mark.verify
    def test_offline_config_and_bundled_geodata(self, shim, tmp_path):
        config = tmp_path / "config.json"
        config.write_text(json.dumps({
            "log": {"loglevel": "warning"},
            "outbounds": [{"protocol": "freedom", "tag": "direct"}],
            "routing": {"rules": [
                {"type": "field", "ip": ["geoip:private"], "outboundTag": "direct"},
                {"type": "field", "domain": ["geosite:cn"], "outboundTag": "direct"},
            ]},
        }), encoding="utf-8")
        env = os.environ.copy()
        env.pop("XRAY_LOCATION_ASSET", None)
        result = subprocess.run(
            [str(shim), "run", "-test", "-config", str(config)], cwd=tmp_path,
            env=env, capture_output=True, text=True, timeout=15,
        )
        assert result.returncode == 0, result.stdout + result.stderr
        assert "Configuration OK" in result.stdout + result.stderr
        config.write_text("{invalid json", encoding="utf-8")
        invalid = subprocess.run(
            [str(shim), "run", "-test", "-config", str(config)], cwd=tmp_path,
            env=env, capture_output=True, text=True, timeout=15,
        )
        assert invalid.returncode != 0, "Invalid configuration was accepted"
