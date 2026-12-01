"""Mihomo package contract and bounded offline configuration validation.

These checks do not start a proxy, exercise TUN/routing, or contact providers.
"""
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
)
from tests.lib.platform_utils import under_test
from tests.lib.xpkg_parser import parse_xpkg

PKG_FILE = "pkgs/m/mihomo.lua"
ROOT = Path(__file__).resolve().parents[2]
MINIMAL_CONFIG = """mode: rule
log-level: silent
ipv6: false
geo-auto-update: false
geodata-mode: false
dns:
  enable: false
tun:
  enable: false
rules:
  - MATCH,DIRECT
"""


def _home():
    value = os.environ.get("XLINGS_HOME")
    if not value:
        pytest.skip("Live checks require an isolated XLINGS_HOME")
    return Path(value)


def _xlings(*args):
    name = "xlings.exe" if os.name == "nt" else "xlings"
    native = _home() / "bin" / name
    executable = str(native) if native.is_file() else shutil.which(name)
    assert executable, f"Native {name} executable unavailable"
    result = subprocess.run(
        [executable, *args, "--agent"], capture_output=True, text=True,
        timeout=180, cwd=ROOT,
    )
    assert result.returncode == 0, result.stdout + result.stderr


def _mihomo(*args, home, source=None):
    name = "mihomo.exe" if os.name == "nt" else "mihomo"
    subos_names = dict.fromkeys((os.environ.get("XLINGS_TEST_SUBOS", "current"), "current", "default"))
    shim = next((_home() / "subos" / subos / "bin" / name
                 for subos in subos_names
                 if (_home() / "subos" / subos / "bin" / name).is_file()), None)
    assert shim is not None, f"No mihomo shim under {_home()}"
    # Do not inherit user-supplied CLASH config, post-up/down hooks or overrides.
    env = {key: value for key, value in os.environ.items() if not key.startswith("CLASH_")}
    env.update(HOME=str(home), USERPROFILE=str(home), XDG_CONFIG_HOME=str(home))
    return subprocess.run(
        [str(shim), "-d", str(home), *args], input=source,
        capture_output=True, text=True, timeout=10, cwd=home, env=env,
    )


class TestStatic:
    @pytest.mark.static
    @pytest.mark.parametrize("check", [
        assert_required_fields, assert_valid_spec, assert_valid_type,
        assert_valid_xvm_node_kinds, assert_config_registers_package_name,
    ])
    def test_metadata(self, check):
        check(parse_xpkg(PKG_FILE))

    @pytest.mark.static
    def test_no_typos(self):
        assert_no_typos(PKG_FILE)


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
    def test_portable_api_boundary(self):
        source = (ROOT / PKG_FILE).read_text(encoding="utf-8")
        assert not re.search(r'\b(?:path\.|is_host\(|raise\(|os\.(?:arch|host|exists|curdir)\()', source)
        assert set(re.findall(r'import\("([^"]+)"\)', source)) <= {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.system",
            "xim.libxpkg.xvm", "xim.pkgindex.payload",
        }


class TestIndex:
    @pytest.mark.index
    def test_register(self):
        _xlings("config", "--add-xpkg", str(ROOT / PKG_FILE))


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        _xlings("install", under_test("mihomo", os.environ.get("XLINGS_TEST_VERSION", "")), "--yes")


class TestVerify:
    @pytest.mark.verify
    def test_version(self, tmp_path):
        result = _mihomo("-v", home=tmp_path)
        assert result.returncode == 0, result.stdout + result.stderr
        expected = os.environ.get("XLINGS_TEST_VERSION", "1.19.34")
        assert f"Mihomo Meta v{expected} " in result.stdout

    @pytest.mark.verify
    def test_offline_minimal_configuration(self, tmp_path):
        # Stdin bypasses config.Init/default-config creation. MATCH has no GEOIP,
        # GEOSITE, ASN or provider references, so no geodata is needed/downloaded.
        result = _mihomo("-t", "-f", "-", home=tmp_path, source=MINIMAL_CONFIG)
        assert result.returncode == 0, result.stdout + result.stderr
        assert "test is successful" in result.stdout
        assert "download" not in (result.stdout + result.stderr).lower()
        assert not list(tmp_path.rglob("*.mmdb"))
        assert not list(tmp_path.rglob("*.dat"))
        assert not (tmp_path / "config.yaml").exists()

    @pytest.mark.verify
    def test_rejects_invalid_rule(self, tmp_path):
        result = _mihomo("-t", "-f", "-", home=tmp_path,
                         source=MINIMAL_CONFIG.replace("MATCH,DIRECT", "MATCH,missing-proxy"))
        assert result.returncode != 0
        assert "test failed" in result.stdout
