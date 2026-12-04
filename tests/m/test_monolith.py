"""Official monolith CLI resources and a loopback-only page archive lifecycle."""
import base64
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import threading

import pytest

from tests.lib.assertions import (
    assert_no_bashrc_modification, assert_no_direct_path_modification,
    assert_no_direct_pkg_manager, assert_no_exec_xvm, assert_no_typos,
    assert_required_fields, assert_uses_new_api, assert_valid_spec,
    assert_valid_type, assert_valid_xvm_node_kinds,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

ROOT = Path(__file__).resolve().parents[2]
PKG_FILE = "pkgs/m/monolith.lua"
VERSION = "2.12.0"


def run_xlings(*args):
    assert os.environ.get("XLINGS_HOME"), "Set an isolated XLINGS_HOME for native checks"
    binary = Path(xlings_home()) / "bin" / ("xlings.exe" if os.name == "nt" else "xlings")
    command = str(binary) if binary.is_file() else shutil.which("xlings")
    assert command, "xlings is required"
    result = subprocess.run([command, *args], capture_output=True, text=True,
                            encoding="utf-8", errors="replace", timeout=120)
    output = result.stdout + result.stderr
    assert result.returncode == 0 and "[error]" not in output.lower(), output
    return output


def shim():
    base = Path(xlings_home()) / "subos"
    subos = os.environ.get("XLINGS_TEST_SUBOS")
    for name in ([subos] if subos else ["current", "default"]):
        if (base / name / "bin").is_dir():
            return base / name / "bin" / ("monolith.exe" if os.name == "nt" else "monolith")
    pytest.fail("No active subos bin directory")


def assert_archive(tmp_path):
    requested = []
    resources = {
        "/": ("text/html", b'<!doctype html><html><head><title>Archived fixture</title>'
               b'<link rel="stylesheet" href="/main.css"></head><body>'
               b'<h1>Offline page</h1><img src="/pixel.png"></body></html>'),
        "/main.css": ("text/css", b"h1 { color: rgb(1, 2, 3); }"),
        "/pixel.png": ("image/png", base64.b64decode(
            "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jRZkAAAAASUVORK5CYII=")),
    }

    class Handler(BaseHTTPRequestHandler):
        def do_GET(self):
            requested.append(self.path)
            if self.path not in resources:
                self.send_error(404)
                return
            content_type, body = resources[self.path]
            self.send_response(200)
            self.send_header("Content-Type", content_type)
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)

        def log_message(self, *_args):
            pass

    server = ThreadingHTTPServer(("127.0.0.1", 0), Handler)
    worker = threading.Thread(target=server.serve_forever, daemon=True)
    worker.start()
    output = tmp_path / "saved.html"
    env = {**os.environ, "NO_PROXY": "127.0.0.1", "no_proxy": "127.0.0.1"}
    try:
        result = subprocess.run(
            [str(shim()), "--quiet", "--no-metadata", "--output", str(output),
             f"http://127.0.0.1:{server.server_port}/"],
            capture_output=True, text=True, timeout=20, env=env,
        )
        assert result.returncode == 0, result.stdout + result.stderr
    finally:
        server.shutdown()
        server.server_close()
        worker.join(timeout=5)
    archived = output.read_text(encoding="utf-8")
    assert "Offline page" in archived and "Archived fixture" in archived
    assert {"/", "/main.css", "/pixel.png"} <= set(requested)
    assert "data:image/png;base64," in archived
    assert '<style' in archived or 'data:text/css' in archived
    assert 'src="/pixel.png"' not in archived and 'href="/main.css"' not in archived


class TestStatic:
    @pytest.mark.static
    def test_package_contract(self):
        meta = parse_xpkg(PKG_FILE)
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_valid_xvm_node_kinds(meta)
        assert_no_typos(PKG_FILE)

    @pytest.mark.static
    def test_resource_matrix(self):
        lua = shutil.which("lua5.4") or shutil.which("lua")
        assert lua, "Lua is required to evaluate resources"
        source = r'''
function import() end
assert(loadfile(arg[1]))()
assert(package.spec == "2")
for _, platform in ipairs({"linux", "macosx", "windows"}) do
    local p = package.xpm[platform]
    local hashes = p[p.latest.ref].sha256
    assert(hashes.x86_64)
    if platform ~= "windows" then assert(hashes.aarch64) else assert(not hashes.aarch64) end
    for arch, hash in pairs(hashes) do
        assert(arch == "x86_64" or arch == "aarch64")
        assert(#hash == 64 and hash:match("^[a-f0-9]+$"))
        assert(package.extensions.autoupdate.resources.GLOBAL.url[platform][arch])
    end
end
'''
        subprocess.run([lua, "-", PKG_FILE], input=source, text=True,
                       capture_output=True, check=True, timeout=10, cwd=ROOT)


class TestIsolation:
    @pytest.mark.isolation
    def test_no_global_changes(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        source = (ROOT / PKG_FILE).read_text(encoding="utf-8")
        assert not re.search(r'\b(?:path\.|is_host\(|os\.host\(|raise\()', source)


class TestIndex:
    @pytest.mark.index
    def test_register_and_search(self):
        run_xlings("config", "--add-xpkg", str(ROOT / PKG_FILE))
        assert "monolith" in run_xlings("search", under_test("monolith"), "--agent")


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install_reinstall_and_remove(self, tmp_path):
        target = under_test("monolith", os.environ.get("XLINGS_TEST_VERSION", VERSION))
        run_xlings("install", target, "--yes", "--agent")
        route = shim()
        assert route.is_file()
        exe = "monolith.exe" if os.name == "nt" else "monolith"
        payloads = [p for p in (Path(xlings_home()) / "data" / "xpkgs").glob("*-x-monolith/*")
                    if (p / "bin" / exe).is_file()]
        assert payloads, "Install must provide real package files"
        if os.name == "nt":
            assert all((p / "bin" / "vcruntime140.dll").is_file() for p in payloads)
        assert_archive(tmp_path)
        run_xlings("install", target, "--yes", "--agent")
        run_xlings("list", "monolith", "--agent")
        run_xlings("remove", target, "--yes", "--agent")
        assert not route.exists() and not route.is_symlink()
        assert all(not p.exists() for p in payloads)
        registry = json.loads((route.parent.parent / ".xlings.json").read_text(encoding="utf-8"))
        assert not (registry.get("workspace") or {}).get("monolith")
        # Leave the CLI installed for verify tests and the CI harness's final cleanup.
        run_xlings("install", target, "--yes", "--agent")


class TestVerify:
    @pytest.mark.verify
    def test_version_and_archive(self, tmp_path):
        result = subprocess.run([str(shim()), "--version"], text=True,
                                capture_output=True, timeout=20)
        assert result.returncode == 0, result.stdout + result.stderr
        assert "monolith " + os.environ.get("XLINGS_TEST_VERSION", VERSION) in result.stdout
        assert_archive(tmp_path)
