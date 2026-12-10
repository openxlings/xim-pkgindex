"""Notify's isolated lifecycle and real local webhook delivery on every OS."""
from http.server import BaseHTTPRequestHandler, HTTPServer
import json
import os
from pathlib import Path
import re
import subprocess
import threading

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
    assert_xim_add_succeeds,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xlings_client import XlingsClient
from tests.lib.xpkg_parser import parse_xpkg
from tests.lib.xvm_client import XvmClient

PKG_FILE = "pkgs/n/notify.lua"
VERSION = "1.0.7"


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


@pytest.mark.static
def test_metadata(meta):
    assert_required_fields(meta)
    assert_valid_spec(meta)
    assert_valid_type(meta)
    assert_no_typos(PKG_FILE)
    assert_config_registers_package_name(meta)
    assert_valid_xvm_node_kinds(meta)


@pytest.mark.isolation
@pytest.mark.parametrize("check", [
    assert_no_exec_xvm,
    assert_no_bashrc_modification,
    assert_no_direct_path_modification,
    assert_no_direct_pkg_manager,
    assert_uses_new_api,
])
def test_isolation(check):
    check(PKG_FILE)


@pytest.mark.isolation
def test_runtime_api_boundary(meta):
    assert set(meta.imports) <= {
        "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.xvm",
        "xim.pkgindex.payload", "xim.pkgindex.shell",
    }
    assert not re.search(r"\b(?:path\.|is_host\(|os\.host\(|raise\()", meta.raw_content)


@pytest.mark.index
def test_index_registration():
    assert_xim_add_succeeds(PKG_FILE)


@pytest.fixture(scope="module")
def installed_cli():
    package = under_test("notify", VERSION)
    ok, out = XlingsClient.install(package)
    assert ok, out
    subos = os.environ.get("XLINGS_TEST_SUBOS", "current")
    shim = Path(xlings_home()) / "subos" / subos / "bin" / "notify"
    if os.name == "nt":
        shim = shim.with_suffix(".exe")
    try:
        assert shim.is_file(), f"Missing installed SubOS shim: {shim}"
        yield shim
    finally:
        ok, out = XlingsClient.remove(package)
        assert ok, out
        assert not shim.exists(), f"Uninstall left a shim: {shim}"
        assert not XvmClient.is_registered("notify")


@pytest.mark.lifecycle
def test_release_registration(installed_cli):
    info = XvmClient.info("notify")
    assert info is not None
    assert info["version"].split(":")[-1] == VERSION


@pytest.mark.verify
@pytest.mark.parametrize("source", ["stdin", "file"])
def test_custom_webhook_delivery(installed_cli, tmp_path, source):
    received = []

    class Handler(BaseHTTPRequestHandler):
        def do_POST(self):
            body = self.rfile.read(int(self.headers["Content-Length"]))
            received.append((self.path, self.headers["Content-Type"], body))
            self.send_response(200)
            self.end_headers()
            self.wfile.write(b"ok")

        def log_message(self, *_):
            pass

    server = HTTPServer(("127.0.0.1", 0), Handler)
    thread = threading.Thread(target=server.serve_forever, daemon=True)
    thread.start()
    provider = tmp_path / "providers.yaml"
    provider.write_text(
        'custom:\n  - id: local-test\n'
        f'    custom_webhook_url: "http://127.0.0.1:{server.server_port}/notification"\n'
        '    custom_method: POST\n'
        '    custom_format: \'{"text":{{dataJsonString}}}\'\n'
        '    custom_headers:\n      Content-Type: application/json\n',
        encoding="utf-8",
    )
    config = tmp_path / "config.yaml"
    config.write_text("{}\n", encoding="utf-8")
    message = 'local notification: "quoted" and \\ backslash'
    args = [str(installed_cli), "-disable-update-check", "-silent",
            "-config", str(config), "-provider-config", str(provider),
            "-provider", "custom", "-id", "local-test"]
    if source == "file":
        data = tmp_path / "message.txt"
        data.write_text(message + "\n", encoding="utf-8")
        args += ["-data", str(data)]
    # Never read or write the runner's notification credentials or user config.
    env = {**os.environ, "HOME": str(tmp_path), "USERPROFILE": str(tmp_path),
           "XDG_CONFIG_HOME": str(tmp_path / "config"),
           "APPDATA": str(tmp_path / "appdata"), "NO_PROXY": "127.0.0.1",
           "no_proxy": "127.0.0.1"}
    try:
        result = subprocess.run(
            args, input=message + "\n" if source == "stdin" else "",
            capture_output=True, text=True, encoding="utf-8", timeout=20,
            cwd=tmp_path, env=env,
        )
        assert result.returncode == 0, result.stdout + result.stderr
        assert len(received) == 1, (received, result.stdout, result.stderr)
        path, content_type, body = received[0]
        assert path == "/notification"
        assert content_type == "application/json"
        assert json.loads(body) == {"text": message}
    finally:
        server.shutdown()
        thread.join(timeout=5)
        server.server_close()
