"""CloudflareSpeedTest: portable payload and offline-only CLI verification."""
import ipaddress
import os
from pathlib import Path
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
    assert_xvm_registered,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "cloudflarespeedtest"
PKG_FILE = "pkgs/c/cloudflarespeedtest.lua"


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

    @pytest.mark.static
    def test_no_typos(self):
        assert_no_typos(PKG_FILE)


class TestIsolation:
    @pytest.mark.isolation
    def test_isolation(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)


class TestIndex:
    @pytest.mark.index
    def test_registration(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test(PKG))


def _subos():
    home = Path(xlings_home()) / "subos"
    if os.environ.get("XLINGS_TEST_SUBOS"):
        return home / os.environ["XLINGS_TEST_SUBOS"]
    for name in ("current", "default"):
        if (home / name / ".xlings.json").is_file():
            return home / name
    pytest.fail(f"No installed SubOS registry in {home}")


def _payload():
    roots = list((Path(xlings_home()) / "data" / "xpkgs").glob(f"*-x-{PKG}/*"))
    exe = "cfst.exe" if os.name == "nt" else "cfst"
    roots = [root for root in roots if (root / exe).is_file()]
    assert roots, "Installed executable is absent from the package payload"
    return roots


class TestVerify:
    @pytest.mark.verify
    def test_offline_help_and_version(self, tmp_path):
        # -v calls an upstream update endpoint. -h prints both help and version
        # before loading IPs or starting any network test, even from an empty cwd.
        exe = "cfst.exe" if os.name == "nt" else "cfst"
        shim = _subos() / "bin" / exe
        assert shim.is_file(), f"Missing cfst route: {shim}"
        result = subprocess.run(
            [str(shim), "-h"], cwd=tmp_path, capture_output=True,
            text=True, encoding="utf-8", timeout=15,
        )
        output = result.stdout + result.stderr
        assert result.returncode == 0, output
        assert "CloudflareSpeedTest v" in output, output
        assert "-f ip.txt" in output, output
        assert "-o result.csv" in output, output
        assert list(tmp_path.iterdir()) == [], "Help must not create result/config files"

    @pytest.mark.verify
    def test_bundled_ip_data(self):
        for root in _payload():
            for filename, version in (("ip.txt", 4), ("ipv6.txt", 6)):
                networks = [
                    ipaddress.ip_network(line.strip())
                    for line in (root / filename).read_text(encoding="utf-8").splitlines()
                    if line.strip()
                ]
                assert networks, f"Empty bundled {filename}"
                assert all(network.version == version for network in networks)

    @pytest.mark.verify
    def test_registered(self, monkeypatch):
        monkeypatch.setenv("XLINGS_TEST_SUBOS", _subos().name)
        assert_xvm_registered("cfst")
