"""V2Ray metadata, isolation, and real offline CLI/data verification."""
import json
import os
from pathlib import Path
import re
import subprocess
import uuid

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

PKG = "v2ray"
VERSION = "5.53.0"
PKG_FILE = "pkgs/v/v2ray.lua"


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


@pytest.mark.static
class TestStatic:
    def test_metadata(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert meta.spec == "2"
        assert_valid_type(meta)
        assert_no_typos(PKG_FILE)
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)
        assert meta.programs == ["v2ray"]
        assert set(meta.platforms) == {"linux", "macosx", "windows"}

    def test_portable_hooks(self, meta):
        assert all(name.startswith(("xim.libxpkg.", "xim.pkgindex.")) for name in meta.imports)
        assert not re.search(r"\b(?:path\.|os\.host\(|is_host\(|raise\(|try\s*\{)", meta.raw_content)
        assert meta.has_installed


@pytest.mark.isolation
class TestIsolation:
    def test_isolated_registration(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)


@pytest.mark.index
class TestIndex:
    def test_register(self):
        assert_xim_add_succeeds(PKG_FILE)


@pytest.mark.lifecycle
class TestLifecycle:
    def test_install(self):
        assert_install_succeeds(under_test(PKG, VERSION))


def installed_paths():
    home = Path(xlings_home())
    namespace = under_test(PKG).split(":")[0]
    payload = home / "data" / "xpkgs" / f"{namespace}-x-{PKG}" / VERSION
    executable = "v2ray.exe" if os.name == "nt" else "v2ray"
    for name in ("current", "default"):
        shim = home / "subos" / name / "bin" / executable
        if shim.is_file():
            return payload, shim
    raise AssertionError(f"No executable V2Ray shim under {home / 'subos'}")


def run_cli(shim, *args, cwd=None):
    result = subprocess.run([str(shim), *args], cwd=cwd, capture_output=True,
                            text=True, timeout=30)
    assert result.returncode == 0, result.stdout + result.stderr
    return result.stdout + result.stderr


@pytest.mark.verify
class TestVerify:
    def test_payload_and_license(self):
        payload, _ = installed_paths()
        executable = "v2ray.exe" if os.name == "nt" else "v2ray"
        for name in (executable, "geoip.dat", "geosite.dat", "geoip-only-cn-private.dat", "LICENSE"):
            assert (payload / name).stat().st_size > 0, name
        assert "Copyright (c) 2015-2025 V2Fly Community" in (payload / "LICENSE").read_text()
        assert not (payload / "systemd").exists()
        assert not (payload / "config.json").exists()

    def test_version_help_and_uuid(self, tmp_path):
        _, shim = installed_paths()
        assert f"V2Ray {VERSION}" in run_cli(shim, "version", cwd=tmp_path)
        assert "without launching V2Ray server" in run_cli(shim, "help", "test", cwd=tmp_path)
        uuid.UUID(run_cli(shim, "uuid", cwd=tmp_path).strip())

    def test_offline_configuration_and_bundled_geodata(self, tmp_path):
        _, shim = installed_paths()
        config = tmp_path / "offline.json"
        config.write_text(json.dumps({
            "log": {"loglevel": "warning"},
            "inbounds": [],
            "outbounds": [{"protocol": "freedom", "tag": "direct", "settings": {}}],
            "routing": {"rules": [
                {"type": "field", "domain": ["geosite:cn"], "outboundTag": "direct"},
                {"type": "field", "ip": ["geoip:private"], "outboundTag": "direct"},
            ]},
        }), encoding="utf-8")
        assert "Configuration OK" in run_cli(shim, "test", "-c", str(config), cwd=tmp_path)
