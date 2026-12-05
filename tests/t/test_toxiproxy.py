"""Tests for the Toxiproxy server and CLI package."""
import json
import os
from pathlib import Path
import re
import socket
import subprocess
import time
import urllib.error
import urllib.request

import pytest

from tests.lib.assertions import (
    assert_config_registers_package_name,
    assert_install_succeeds,
    assert_no_bashrc_modification,
    assert_no_direct_path_modification,
    assert_no_direct_pkg_manager,
    assert_no_exec_xvm,
    assert_required_fields,
    assert_uses_new_api,
    assert_valid_spec,
    assert_valid_type,
    assert_valid_xvm_node_kinds,
    assert_xim_add_succeeds,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "toxiproxy"
PKG_FILE = "pkgs/t/toxiproxy.lua"
VERSION = "2.13.0"
REPO = Path(__file__).resolve().parents[2]


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_package_metadata(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert meta.programs == ["toxiproxy-server", "toxiproxy-cli"]
        assert meta.platforms == {"linux": True, "macosx": True, "windows": True}

    @pytest.mark.static
    def test_xvm_registration(self, meta):
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)


class TestIndex:
    @pytest.mark.index
    def test_xim_add(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestIsolation:
    @pytest.mark.isolation
    def test_recipe_uses_supported_apis(self):
        source = str(REPO / PKG_FILE)
        assert_uses_new_api(source)
        assert_no_bashrc_modification(source)
        assert_no_direct_path_modification(source)
        assert_no_direct_pkg_manager(source)
        assert_no_exec_xvm(source)
        assert not re.search(r"\b(?:path\.|is_host\(|os\.host\(|raise\()", Path(source).read_text())


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test(PKG), timeout=180)


class TestVerify:
    def _binary(self, name):
        configured = os.environ.get("XLINGS_TEST_SUBOS")
        candidates = [configured] if configured else ["current", "default"]
        suffix = ".exe" if os.name == "nt" else ""
        for subos in candidates:
            binary = Path(xlings_home()) / "subos" / subos / "bin" / (name + suffix)
            if binary.is_file():
                return str(binary)
        pytest.fail(f"Missing {name} xvm shim in the isolated subos")

    @pytest.mark.verify
    def test_server_and_cli_on_loopback(self):
        server = self._binary("toxiproxy-server")
        cli = self._binary("toxiproxy-cli")
        with socket.socket() as listener:
            listener.bind(("127.0.0.1", 0))
            port = listener.getsockname()[1]
        process = subprocess.Popen(
            [server, "-host", "127.0.0.1", "-port", str(port)],
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )
        opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
        host = f"http://127.0.0.1:{port}"

        def run_cli(*args):
            return subprocess.run(
                [cli, "--host", host, *args], check=True,
                capture_output=True, text=True, timeout=10,
            )

        try:
            deadline = time.monotonic() + 10
            while True:
                try:
                    with opener.open(host + "/version", timeout=1) as response:
                        assert response.status == 200
                        assert VERSION in response.read().decode()
                    break
                except (urllib.error.URLError, TimeoutError):
                    if process.poll() is not None:
                        pytest.fail("toxiproxy-server exited before its API became ready")
                    if time.monotonic() >= deadline:
                        pytest.fail("toxiproxy-server did not become ready on loopback")
                    time.sleep(0.1)
            run_cli("create", "-l", "127.0.0.1:0", "-u", "127.0.0.1:9", "isolated-proxy")
            with opener.open(host + "/proxies/isolated-proxy", timeout=2) as response:
                proxy = json.load(response)
            assert proxy["name"] == "isolated-proxy"
            assert proxy["upstream"] == "127.0.0.1:9"
            assert proxy["enabled"] is True
            assert "isolated-proxy" in run_cli("list").stdout
            run_cli("toxic", "add", "-t", "latency", "-a", "latency=1", "isolated-proxy")
            with opener.open(host + "/proxies/isolated-proxy/toxics", timeout=2) as response:
                toxics = json.load(response)
            assert any(t["type"] == "latency" and t["attributes"]["latency"] == 1 for t in toxics)
            run_cli("delete", "isolated-proxy")
            with opener.open(host + "/proxies", timeout=2) as response:
                assert json.load(response) == {}
        finally:
            process.terminate()
            try:
                process.wait(timeout=5)
            except subprocess.TimeoutExpired:
                process.kill()
                process.wait(timeout=5)
