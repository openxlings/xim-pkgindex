"""Tests for the Naabu package."""
import re
import shutil
import socket
import subprocess
import tempfile
from pathlib import Path

import pytest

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
)
from tests.lib.platform_utils import skip_if_not, under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "naabu"
PKG_FILE = "pkgs/n/naabu.lua"
VERSION = "2.7.0"
REPO = Path(__file__).resolve().parents[2]


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_required_fields(self, meta):
        assert_required_fields(meta)

    @pytest.mark.static
    def test_spec_and_type(self, meta):
        assert_valid_spec(meta)
        assert meta.spec == "2"
        assert_valid_type(meta)

    @pytest.mark.static
    def test_metadata_and_resources(self, meta):
        assert_no_typos(PKG_FILE)
        assert meta.name == PKG
        assert meta.programs == [PKG]
        source = (REPO / PKG_FILE).read_text(encoding="utf-8")
        assert 'archs = {"x86_64", "aarch64"}' in source
        assert_valid_xvm_node_kinds(meta)
        assert_config_registers_package_name(meta)
        for platform in ("linux", "macosx", "windows"):
            assert_platform_supported(meta, platform)
        source = (REPO / PKG_FILE).read_text(encoding="utf-8")
        assert "ld-musl-x86_64.so.1" in source
        assert "libpcap" not in source[source.find("package =") :]
        assert 'source = "https://github.com/projectdiscovery/naabu/releases/download/v${version}' in source
        assert "xpm =" in source
        assert "extensions =" in source

    @pytest.mark.static
    def test_sha256_matrix(self, meta):
        expected = {
            "linux": {
                "x86_64": "0cc77c0ca32d2f519ffbaa7665bb0e7c88c40753ab22f03551d453a1a823e9f0",
                "aarch64": "e88af9bbfd777e2ffab6f84696747ba74de98fafeda882c078d158a610dbd86e",
            },
            "macosx": {
                "x86_64": "97eed2223ba5bc0958621569dc92e8c4c257ec3d3ee3c1a9baddf23f152eb825",
                "aarch64": "25caf00cfbba2b36aa5285c7605909e2bb668dac98729ba939ad3061df9551cf",
            },
            "windows": {
                "x86_64": "57f014880ec4d8cfe9d23d7a185d1b478f7867fc6f5fef63be1af835a4c5639a",
            },
        }
        for platform, hashes in expected.items():
            source = (REPO / PKG_FILE).read_text(encoding="utf-8")
            assert f'latest"] = {{ ref = "{VERSION}" }}' in source
            for digest in hashes.values():
                assert digest in source
            pass
    @pytest.mark.static
    def test_lua_isolation_contract(self):
        src = (REPO / PKG_FILE).read_text(encoding="utf-8")
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        assert set(re.findall(r'import\("([^"]+)"\)', src)) <= {
            "xim.libxpkg.fs",
            "xim.libxpkg.pkginfo",
            "xim.libxpkg.xvm",
            "xim.pkgindex.payload",
            "xim.pkgindex.shell",
        }
        assert not re.search(r"\b(?:path\.|is_host\(|os\.host\(|raise\()", src)

    @pytest.mark.static
    @pytest.mark.skipif(shutil.which("luac") is None, reason="no luac on this machine")
    def test_lua_syntax(self):
        result = subprocess.run(["luac", "-p", str(REPO / PKG_FILE)], capture_output=True, text=True)
        assert result.returncode == 0, result.stderr


class TestIndex:
    @pytest.mark.index
    def test_xim_add(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestIsolation:
    @pytest.mark.isolation
    def test_no_forbidden_operations(self):
        src = (REPO / PKG_FILE).read_text(encoding="utf-8")
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        assert "os.exec" not in src


class TestLifecycle:
    @pytest.mark.lifecycle
    @skip_if_not("linux")
    def test_install(self):
        assert_install_succeeds(under_test(PKG), timeout=180)


@skip_if_not("linux")
class TestVerify:
    def _bin(self) -> str:
        home = Path(xlings_home())
        for subos in ("current", "default"):
            candidate = home / "subos" / subos / "bin" / PKG
            if candidate.is_file():
                return str(candidate)
        found = shutil.which(PKG)
        assert found, "naabu xvm shim is missing"
        return found

    @pytest.mark.verify
    def test_version(self):
        with tempfile.TemporaryDirectory() as home:
            result = subprocess.run(
                [self._bin(), "-disable-update-check", "-version"],
                stdin=subprocess.DEVNULL, capture_output=True, text=True, check=True,
                timeout=15, env={"HOME": home, "XDG_CONFIG_HOME": f"{home}/config"},
            )
            assert VERSION in result.stdout + result.stderr

    @pytest.mark.verify
    def test_loopback_connect_scan(self):
        listener = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
        listener.bind(("127.0.0.1", 0))
        listener.listen(1)
        port = listener.getsockname()[1]
        try:
            with tempfile.TemporaryDirectory() as home:
                env = {"HOME": home, "XDG_CONFIG_HOME": f"{home}/config", "PATH": str(Path(self._bin()).parent)}
                result = subprocess.run(
                    [self._bin(), "-disable-update-check", "-auth=false", "-dashboard=false",
                     "-host", "127.0.0.1", "-p", str(port), "-scan-type", "CONNECT",
                     "-Pn", "-no-stdin", "-silent", "-no-color", "-rate", "100", "-retries", "0"],
                    stdin=subprocess.DEVNULL, capture_output=True, text=True, timeout=30, env=env,
                )
                output = result.stdout + result.stderr
                assert result.returncode == 0, output
                assert str(port) in output, output
        finally:
            listener.close()

    @pytest.mark.verify
    def test_xvm_registered(self):
        assert_xvm_registered(PKG)
