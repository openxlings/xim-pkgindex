"""Official blackbox exporter payload, native shim and unprivileged HTTP probe."""
import json
import os
from pathlib import Path
import shutil
import socket
import subprocess
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.error import URLError
from urllib.request import urlopen

import pytest

from tests.lib.assertions import (
    assert_no_bashrc_modification, assert_no_direct_path_modification,
    assert_no_direct_pkg_manager, assert_no_exec_xvm, assert_no_typos,
    assert_required_fields, assert_uses_new_api, assert_valid_spec,
    assert_valid_type, assert_valid_xvm_node_kinds,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG_FILE = "pkgs/b/blackbox-exporter.lua"
VERSION = "0.29.1"


def _xlings(*args):
    name = "xlings.exe" if os.name == "nt" else "xlings"
    executable = Path(xlings_home()) / "bin" / name
    if not executable.is_file():
        executable = shutil.which(name)
    assert executable, "native xlings executable missing"
    return subprocess.run([str(executable), *args], capture_output=True,
                          text=True, timeout=180, check=True)


class TestStatic:
    @pytest.mark.static
    def test_metadata(self):
        meta = parse_xpkg(PKG_FILE)
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_valid_xvm_node_kinds(meta)
        assert_no_typos(PKG_FILE)
        assert meta.programs == ["blackbox_exporter"]
        assert set(meta.platforms) == {"linux", "macosx", "windows"}
        assert meta.has_installed


class TestIsolation:
    @pytest.mark.isolation
    def test_subos_only(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)


class TestIndex:
    @pytest.mark.index
    def test_registration(self):
        _xlings("config", "--add-xpkg", str(Path(PKG_FILE).resolve()))


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        _xlings("install", under_test("blackbox-exporter", version), "-y")


@pytest.fixture
def exporter_paths():
    home = Path(xlings_home())
    base = home / "subos"
    subos = os.environ.get("XLINGS_TEST_SUBOS") or (
        "current" if (base / "current" / "bin").is_dir() else "default"
    )
    name = "blackbox_exporter.exe" if os.name == "nt" else "blackbox_exporter"
    shim = base / subos / "bin" / name
    assert shim.is_file(), f"missing native shim: {shim}"
    namespace = "local" if under_test("blackbox-exporter").startswith("local:") else "xim"
    payload = home / "data" / "xpkgs" / f"{namespace}-x-blackbox-exporter" / os.environ.get(
        "XLINGS_TEST_VERSION", VERSION)
    for filename in (name, "blackbox.yml", "LICENSE", "NOTICE"):
        assert (payload / filename).is_file(), f"missing official payload: {filename}"
    assert not (base / subos / "bin" / "blackbox-exporter").exists(), "group must not create a broken shim"
    workspace = json.loads((base / subos / ".xlings.json").read_text(encoding="utf-8"))["workspace"]
    assert "blackbox-exporter" in workspace and "blackbox_exporter" in workspace
    return shim, payload


class TestVerify:
    @pytest.mark.verify
    def test_version_and_example_config(self, exporter_paths):
        shim, payload = exporter_paths
        version = subprocess.run([str(shim), "--version"], capture_output=True,
                                 text=True, timeout=15, check=True)
        assert os.environ.get("XLINGS_TEST_VERSION", VERSION) in version.stdout + version.stderr
        subprocess.run([str(shim), f"--config.file={payload / 'blackbox.yml'}", "--config.check"],
                       capture_output=True, text=True, timeout=15, check=True)

    @pytest.mark.verify
    def test_loopback_http_probe(self, exporter_paths, tmp_path):
        shim, payload = exporter_paths

        class Target(BaseHTTPRequestHandler):
            def do_GET(self):
                self.send_response(200)
                self.end_headers()
                self.wfile.write(b"blackbox-exporter local probe\n")

            def log_message(self, *args):
                pass

        target = ThreadingHTTPServer(("127.0.0.1", 0), Target)
        thread = threading.Thread(target=target.serve_forever, daemon=True)
        thread.start()
        with socket.socket() as sock:
            sock.bind(("127.0.0.1", 0))
            exporter_port = sock.getsockname()[1]
        process = None
        try:
            with (tmp_path / "exporter.log").open("w", encoding="utf-8") as log:
                process = subprocess.Popen([
                    str(shim), f"--config.file={payload / 'blackbox.yml'}",
                    f"--web.listen-address=127.0.0.1:{exporter_port}",
                ], stdout=log, stderr=subprocess.STDOUT)
                deadline = time.monotonic() + 10
                url = (f"http://127.0.0.1:{exporter_port}/probe?module=http_2xx"
                       f"&target=http://127.0.0.1:{target.server_port}/")
                while True:
                    assert process.poll() is None, (tmp_path / "exporter.log").read_text(encoding="utf-8")
                    try:
                        with urlopen(url, timeout=2) as response:
                            metrics = response.read().decode()
                        break
                    except URLError:
                        if time.monotonic() >= deadline:
                            pytest.fail((tmp_path / "exporter.log").read_text(encoding="utf-8"))
                        time.sleep(0.05)
                assert "probe_success 1" in metrics
                assert "probe_http_status_code 200" in metrics
        finally:
            if process is not None and process.poll() is None:
                process.terminate()
                try:
                    process.wait(timeout=5)
                except subprocess.TimeoutExpired:
                    process.kill()
                    process.wait(timeout=5)
            target.shutdown()
            target.server_close()
            thread.join(timeout=5)
