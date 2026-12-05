"""Curlie: isolated curl dependency, complete payloads, and loopback HTTP requests."""
import json
import os
from pathlib import Path
import re
import shutil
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
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "curlie"
PKG_FILE = "pkgs/c/curlie.lua"
ROOT = Path(__file__).resolve().parents[2]


def run_xlings(*args):
    binary = shutil.which("xlings")
    assert binary, "xlings is required for native package checks"
    result = subprocess.run([binary, *args], capture_output=True, text=True,
                            encoding="utf-8", errors="replace", timeout=180)
    output = result.stdout + result.stderr
    assert result.returncode == 0 and "[error]" not in output.lower(), output
    return output


def executable():
    suffix = ".exe" if os.name == "nt" else ""
    base = Path(xlings_home()) / "subos"
    subos = os.environ.get("XLINGS_TEST_SUBOS")
    for name in ([subos] if subos else ["current", "default"]):
        shim = base / name / "bin" / (PKG + suffix)
        if shim.is_file():
            return shim
    pytest.fail("Missing installed curlie shim")


def run_curlie(*args):
    shim = executable()
    env = dict(os.environ, PATH=os.pathsep.join((str(shim.parent),
                                               str(Path(xlings_home()) / "bin"))))
    return subprocess.run([str(shim), *args], stdin=subprocess.DEVNULL,
                          env=env, capture_output=True, text=True,
                          encoding="utf-8", timeout=30)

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
        assert_no_typos(PKG_FILE)
        assert_valid_xvm_node_kinds(meta)
        assert_config_registers_package_name(meta)
        assert set(meta.platforms) == {"linux", "windows"}

    @pytest.mark.static
    def test_incomplete_payload_is_not_installed(self):
        lua = shutil.which("lua5.4") or shutil.which("lua")
        if not lua:
            pytest.skip("Lua hook edge-case evaluation runs on Linux CI")
        source = r'''
function import() end
payload = assert(loadfile("libs/payload.lua"))()
dofile(arg[1])
local files = {}
pkginfo = {install_dir = function() return "/store/curlie" end,
           name = function() return "curlie" end}
os.isfile = function(p) return files[p] == true end
assert(not installed())
for _, exe in ipairs({"curlie", "curlie.exe"}) do
    files = {["/store/curlie/" .. exe]=true,
             ["/store/curlie/LICENSE"]=true,
             ["/store/curlie/README.md"]=true}
    assert(installed())
    for _, missing in ipairs({exe, "LICENSE", "README.md"}) do
        files["/store/curlie/" .. missing] = nil
        assert(not installed(), "accepted incomplete payload: " .. missing)
        local ok, err = pcall(payload.require, {exe, "LICENSE", "README.md"})
        assert(not ok and err:find(missing, 1, true), tostring(err))
        files["/store/curlie/" .. missing] = true
    end
end
'''
        result = subprocess.run([lua, "-", PKG_FILE], input=source, cwd=ROOT,
                                capture_output=True, text=True, timeout=30)
        assert result.returncode == 0, result.stdout + result.stderr


class TestIsolation:
    @pytest.mark.isolation
    def test_subos_compliance(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        source = (ROOT / PKG_FILE).read_text(encoding="utf-8")
        assert not re.search(r'\b(?:path\.|os\.(?:host|curdir|execv)\(|is_host\(|raise\()', source)


class TestIndex:
    @pytest.mark.index
    def test_register_and_search(self):
        run_xlings("config", "--add-xpkg", str(ROOT / PKG_FILE))
        assert PKG in run_xlings("search", under_test(PKG), "--agent")


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        run_xlings("install", under_test(PKG), "--yes", "--agent")
        assert executable().is_file()


@pytest.fixture
def http_server():
    requests = []

    class Handler(BaseHTTPRequestHandler):
        def do_GET(self):
            self.respond()

        def do_PUT(self):
            self.respond()

        def respond(self):
            body = self.rfile.read(int(self.headers.get("Content-Length", "0")))
            requests.append((self.command, self.path, dict(self.headers), body))
            payload = json.dumps({"method": self.command, "path": self.path,
                                  "body": body.decode("utf-8")}).encode("utf-8")
            self.send_response(404 if self.path == "/missing" else 200)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(payload)))
            self.end_headers()
            self.wfile.write(payload)

        def log_message(self, *args):
            pass

    server = ThreadingHTTPServer(("127.0.0.1", 0), Handler)
    thread = threading.Thread(target=server.serve_forever, daemon=True)
    thread.start()
    try:
        yield f"http://127.0.0.1:{server.server_port}", requests
    finally:
        server.shutdown()
        server.server_close()
        thread.join(timeout=5)


class TestVerify:
    @pytest.mark.verify
    def test_version_and_curl_dependency(self):
        result = run_curlie("version")
        assert result.returncode == 0, result.stderr
        assert re.match(r"curlie v?\d+\.\d+\.\d+ \(", result.stdout), result.stdout
        if os.environ.get("XLINGS_TEST_VERSION"):
            assert os.environ["XLINGS_TEST_VERSION"] in result.stdout
        registry = executable().parent.parent / ".xlings.json"
        workspace = json.loads(registry.read_text(encoding="utf-8"))["workspace"]
        for name in ("curlie", "curl"):
            assert workspace[name]["active"] in workspace[name]["installed"]
        suffix = ".exe" if os.name == "nt" else ""
        assert (executable().parent / ("curl" + suffix)).is_file()

    @pytest.mark.verify
    def test_get_query_and_json_put(self, http_server):
        url, requests = http_server
        result = run_curlie("-q", "--noproxy", "*", "--max-time", "5", "GET",
                            url + "/query", "q==two words&more")
        assert result.returncode == 0, result.stderr
        response = json.loads(result.stdout)
        assert response["method"] == "GET"
        from urllib.parse import parse_qs, urlsplit
        assert parse_qs(urlsplit(response["path"]).query) == {"q": ["two words&more"]}
        result = run_curlie("-q", "--noproxy", "*", "--max-time", "5", "PUT",
                            url + "/json", "X-Test:local-only", "name=two words")
        assert result.returncode == 0, result.stderr
        response = json.loads(result.stdout)
        assert response["method"] == "PUT" and response["path"] == "/json"
        assert json.loads(response["body"]) == {"name": "two words"}
        assert requests[-1][2]["X-Test"] == "local-only"
        assert requests[-1][2]["Content-Type"] == "application/json"

    @pytest.mark.verify
    def test_http_failure_is_propagated(self, http_server):
        url, _ = http_server
        result = run_curlie("-q", "--noproxy", "*", "--max-time", "5", "--fail",
                            "GET", url + "/missing")
        assert result.returncode == 22, result.stdout + result.stderr
