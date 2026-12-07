"""ATAC: isolated lifecycle, offline collection import/export and loopback HTTP."""
import json
import os
from pathlib import Path
import re
import subprocess
import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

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

PKG = "atac"
PKG_FILE = "pkgs/a/atac.lua"
VERSION = "0.24.0"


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
    assert meta.spec == "2"
    assert meta.name == PKG
    assert meta.programs == [PKG]
    assert set(meta.platforms) == {"linux", "macosx", "windows"}
    assert meta.has_installed and meta.has_install and meta.has_config and meta.has_uninstall
    assert meta.has_xvm_enable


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
        "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.system",
        "xim.libxpkg.xvm", "xim.pkgindex.payload",
    }
    assert not re.search(r"\b(?:path\.|is_host\(|os\.host\(|raise\()", meta.raw_content)


@pytest.mark.index
def test_index_registration():
    assert_xim_add_succeeds(PKG_FILE)


@pytest.fixture(scope="module")
def installed_cli(tmp_path_factory):
    sandbox = tmp_path_factory.mktemp("atac-user")
    data = sandbox / "collections"
    data.mkdir()
    (data / "user-notes.txt").write_text("Keep user collections and configuration.\n", encoding="utf-8")
    env = os.environ.copy()
    for key in ("HOME", "USERPROFILE", "XDG_CONFIG_HOME", "APPDATA", "LOCALAPPDATA"):
        env[key] = str(sandbox)
    for key in list(env):
        if key.lower().endswith("_proxy"):
            del env[key]
    env["NO_PROXY"] = "127.0.0.1,localhost"
    package = under_test(PKG, VERSION)
    ok, output = XlingsClient.install(package, timeout=180)
    assert ok, output
    binary = "atac.exe" if os.name == "nt" else "atac"
    subos = os.environ.get("XLINGS_TEST_SUBOS", "current")
    candidates = [subos, "default"] if subos == "current" else [subos]
    shims = [Path(xlings_home()) / "subos" / name / "bin" / binary for name in candidates]
    shim = next((p for p in shims if p.is_file()), None)
    try:
        assert shim is not None, f"Missing xvm-routed {binary}: {shims}"
        info = XvmClient.info(PKG)
        assert info is not None, "ATAC was not registered in xvm"
        assert info["version"].split(":")[-1] == VERSION
        payloads = list((Path(xlings_home()) / "data" / "xpkgs").glob(f"*-x-atac/{VERSION}/{binary}"))
        assert payloads, "Install reported success without the executable payload"
        yield shim, data, env
    finally:
        saved = {p.relative_to(data): p.read_bytes() for p in data.rglob("*") if p.is_file()}
        ok, output = XlingsClient.remove(package)
        assert ok, output
        assert not any(p.exists() for p in shims), "Uninstall left an ATAC shim"
        assert not XvmClient.is_registered(PKG), "Uninstall left ATAC registered"
        assert not list((Path(xlings_home()) / "data" / "xpkgs").glob(f"*-x-atac/{VERSION}/{binary}"))
        assert saved == {p.relative_to(data): p.read_bytes() for p in data.rglob("*") if p.is_file()}, "Uninstall modified user data"


def _run(installed_cli, *args):
    shim, data, env = installed_cli
    result = subprocess.run(
        [str(shim), "--directory", str(data), "--no-ansi-log", *args],
        cwd=data, env=env, capture_output=True, text=True, encoding="utf-8", timeout=20,
    )
    assert result.returncode == 0, result.stdout + result.stderr
    return result.stdout


@pytest.mark.lifecycle
def test_installed_version(installed_cli):
    assert _run(installed_cli, "--version").strip() == f"atac {VERSION}"


@pytest.mark.verify
def test_offline_collection_import_export(installed_cli):
    _, data, _ = installed_cli
    _run(installed_cli, "collection", "new", "offline")
    _run(installed_cli, "request", "new", "offline/create", "--url", "https://example.invalid/items",
         "--method", "POST", "--body-json", '{"value":42}')
    collection = json.loads((data / "offline.json").read_text(encoding="utf-8"))
    request = collection["requests"][0]
    assert collection["name"] == "offline"
    assert request["url"] == "https://example.invalid/items"
    assert request["protocol"]["method"] == "POST"
    assert json.loads(request["protocol"]["body"]["json"]) == {"value": 42}
    exported = _run(installed_cli, "request", "export", "offline/create", "http")
    assert "POST /items" in exported
    assert "Host: example.invalid" in exported
    assert '{"value":42}' in exported
    source = data / "source.curl"
    source.write_text("curl 'https://example.invalid/imported' -H 'X-Offline: yes'\n", encoding="utf-8")
    _run(installed_cli, "import", "curl", str(source), "imported", "sample")
    imported = json.loads((data / "imported.json").read_text(encoding="utf-8"))["requests"][0]
    assert imported["name"] == "sample"
    assert imported["url"] == "https://example.invalid/imported"
    exported = _run(installed_cli, "request", "export", "imported/sample", "curl")
    assert "https://example.invalid/imported" in exported
    assert "X-Offline: yes" in exported


@pytest.mark.verify
def test_loopback_http_post(installed_cli):
    received = []

    class Handler(BaseHTTPRequestHandler):
        def do_POST(self):
            received.append((self.path, self.headers.get("X-Atac-Test"),
                             json.loads(self.rfile.read(int(self.headers["Content-Length"])))))
            body = b'{"reply":"atac-loopback-ok"}'
            self.send_response(201)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)

        def log_message(self, *_args):
            pass

    server = ThreadingHTTPServer(("127.0.0.1", 0), Handler)
    thread = threading.Thread(target=server.serve_forever, daemon=True)
    thread.start()
    try:
        output = _run(installed_cli, "try", "--url", f"http://127.0.0.1:{server.server_port}/echo",
                      "--method", "POST", "--add-header", "X-Atac-Test", "offline",
                      "--body-json", '{"value":42}', "--no-proxy", "--timeout", "5000",
                      "--status-code", "--no-pretty")
        assert received == [("/echo", "offline", {"value": 42})]
        assert "201" in output
        assert "atac-loopback-ok" in output
    finally:
        server.shutdown()
        server.server_close()
        thread.join(timeout=5)
