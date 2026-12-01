"""Static, isolated-lifecycle, and loopback-only functional tests for glider."""
import http.client
import os
from pathlib import Path
import re
import shutil
import socket
import subprocess
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

import pytest

from tests.lib.assertions import (
    assert_config_registers_package_name,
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
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "glider"
PKG_FILE = "pkgs/g/glider.lua"
VERSION = "0.16.4"
REPO = Path(__file__).resolve().parents[2]


def _run_xlings(*args):
    suffix = ".exe" if os.name == "nt" else ""
    candidate = Path(xlings_home()) / "bin" / ("xlings" + suffix)
    command = str(candidate) if candidate.is_file() else shutil.which("xlings")
    assert command, "xlings is required for index and lifecycle checks"
    result = subprocess.run(
        [command, *args], capture_output=True, text=True, encoding="utf-8",
        errors="replace", timeout=180,
    )
    output = result.stdout + result.stderr
    assert result.returncode == 0 and "[error]" not in output.lower(), output
    return output


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_metadata(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert meta.spec == "2"
        assert_valid_type(meta)
        assert_valid_xvm_node_kinds(meta)
        assert_config_registers_package_name(meta)
        assert_no_typos(PKG_FILE)
        for platform in ("linux", "macosx", "windows"):
            assert_platform_supported(meta, platform)

    @pytest.mark.static
    def test_resource_matrix_and_hashes(self, meta):
        assert set(meta.platforms) == {"linux", "macosx", "windows"}
        source = meta.raw_content
        assert source.count('["latest"] = { ref = "0.16.4" }') == 3
        assert source.count('x86_64 = "') >= 6
        assert source.count('aarch64 = "') >= 6
        digests = re.findall(r'(?<![0-9a-f])[0-9a-f]{64}(?![0-9a-f])', source)
        assert len(digests) == 6
        assert 'glider_${version}_linux_${arch_alias}.tar.gz' in source
        assert 'glider_${version}_darwin_${arch_alias}.tar.gz' in source
        assert 'glider_${version}_windows_${arch_alias}.zip' in source


class TestIsolation:
    @pytest.mark.isolation
    def test_subos_compliance(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        source = (REPO / PKG_FILE).read_text(encoding="utf-8")
        assert not re.search(r"\b(?:path\.|is_host\(|os\.host\(|raise\()", source)
        assert set(re.findall(r'import\("([^"]+)"\)', source)) <= {
            "xim.libxpkg.pkginfo", "xim.libxpkg.xvm",
            "xim.pkgindex.payload", "xim.pkgindex.shell",
        }


class TestIndex:
    @pytest.mark.index
    def test_xim_add(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        out = _run_xlings("install", under_test(PKG, VERSION), "--yes", "--agent")
        assert "installed" in out.lower(), out


class TestVerify:
    def _shim(self):
        suffix = ".exe" if os.name == "nt" else ""
        root = Path(xlings_home()) / "subos"
        selected = os.environ.get("XLINGS_TEST_SUBOS")
        names = [selected] if selected else ["current", "default"]
        for name in names:
            if name:
                candidate = root / name / "bin" / (PKG + suffix)
                if candidate.is_file():
                    return candidate
        raise AssertionError(f"missing installed glider shim under {root}")

    @pytest.mark.verify
    def test_help_and_version(self):
        result = subprocess.run(
            [str(self._shim()), "-h"], capture_output=True, text=True,
            encoding="utf-8", errors="replace", timeout=15,
        )
        output = result.stdout + result.stderr
        assert result.returncode == 0, output
        assert "glider 0.16.4" in output
        assert "-listen" in output and "-forward" in output

    @pytest.mark.verify
    def test_loopback_http_proxy_forwarding(self):
        class Handler(BaseHTTPRequestHandler):
            def do_GET(self):
                if self.path != "/glider-test":
                    self.send_error(404)
                    return
                body = b"glider-loopback-forwarded"
                self.send_response(200)
                self.send_header("Content-Length", str(len(body)))
                self.end_headers()
                self.wfile.write(body)

            def log_message(self, *_args):
                pass

        server = ThreadingHTTPServer(("127.0.0.1", 0), Handler)
        server_thread = threading.Thread(target=server.serve_forever, daemon=True)
        server_thread.start()
        probe = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
        probe.bind(("127.0.0.1", 0))
        proxy_port = probe.getsockname()[1]
        probe.close()
        process = None
        try:
            process = subprocess.Popen(
                [str(self._shim()), "-listen", f"http://127.0.0.1:{proxy_port}",
                 "-forward", "direct://", "-check", "disable"],
                stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                text=True, encoding="utf-8", errors="replace",
            )
            deadline = time.monotonic() + 8
            while time.monotonic() < deadline:
                if process.poll() is not None:
                    stdout, stderr = process.communicate(timeout=2)
                    raise AssertionError(f"glider exited: {stdout}\n{stderr}")
                try:
                    with socket.create_connection(("127.0.0.1", proxy_port), timeout=0.2):
                        break
                except OSError:
                    time.sleep(0.1)
            else:
                raise AssertionError("glider did not bind loopback proxy")

            target_port = server.server_address[1]
            connection = http.client.HTTPConnection("127.0.0.1", proxy_port, timeout=5)
            connection.request("GET", f"http://127.0.0.1:{target_port}/glider-test")
            response = connection.getresponse()
            body = response.read()
            connection.close()
            assert response.status == 200
            assert body == b"glider-loopback-forwarded"
        finally:
            if process is not None and process.poll() is None:
                process.terminate()
                try:
                    process.wait(timeout=5)
                except subprocess.TimeoutExpired:
                    process.kill()
                    process.wait(timeout=5)
            server.shutdown()
            server.server_close()
            server_thread.join(timeout=5)

    @pytest.mark.verify
    def test_xvm_registered(self, monkeypatch):
        if not os.environ.get("XLINGS_TEST_SUBOS"):
            monkeypatch.setenv("XLINGS_TEST_SUBOS", "current")
        assert_xvm_registered(PKG)
