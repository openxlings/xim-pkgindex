"""Official raw binaries and bounded HTTP benchmarks against ephemeral loopback only."""
import json
import os
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
import re
import shutil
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
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

ROOT = Path(__file__).resolve().parents[2]
RECIPE = ROOT / "pkgs/b/bombardier.lua"
EXE = ".exe" if os.name == "nt" else ""
VERSION = os.environ.get("XLINGS_TEST_VERSION", "2.0.2")
HASHES = {
    ("linux", "x86_64"): "d3dc4a9ecec3f8bd43f8c196ad533cb4b79ca55b11fc74c3184231e00a95bc0b",
    ("linux", "aarch64"): "258025ea4dc183bbe3f4ccc7772de1faf2c73700e9f81aa5b84e0c1799d7323c",
    ("macosx", "x86_64"): "27def2847d80cdeec9c3a7fd21ef6be13fc5657c4ee9f61bdb86e307413d8d56",
    ("macosx", "aarch64"): "5d893be6e3e90d660c798b13f7616bdcee6954c04be4f34eb5b45a667e50e18b",
    ("windows", "x86_64"): "8a4559d5981b025523bb5144c4a8ae470b57049f7f27242227dfee71d2a17853",
    ("windows", "aarch64"): "b3041dee4dab0c3210576b3e3ea54b2ab38c9a781dda459582f74af2d1e59872",
}


def run_lua(source):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    assert lua, "Lua is required for recipe checks"
    return subprocess.run(
        [lua, "-", str(RECIPE), str(ROOT / "libs/payload.lua")], input=source,
        cwd=ROOT, text=True, capture_output=True, check=True, timeout=20,
    ).stdout


def run_xlings(*args, env=None):
    client = Path(xlings_home()) / "bin" / ("xlings" + EXE)
    command = str(client) if client.is_file() else shutil.which("xlings")
    assert command, "xlings is required"
    result = subprocess.run(
        [command, *args, "--agent"], capture_output=True, text=True,
        encoding="utf-8", errors="replace", timeout=240, env=env,
    )
    output = result.stdout + result.stderr
    assert result.returncode == 0 and "[error]" not in output.lower(), output
    return output


def bombardier_binary():
    base = Path(xlings_home()) / "subos"
    selected = os.environ.get("XLINGS_TEST_SUBOS")
    for name in ([selected] if selected else ["current", "default"]):
        binary = base / name / "bin" / ("bombardier" + EXE)
        if binary.is_file():
            return binary
    pytest.fail("Missing bombardier xvm shim")


@pytest.mark.static
def test_metadata():
    meta = parse_xpkg(str(RECIPE))
    for check in (assert_required_fields, assert_valid_spec, assert_valid_type,
                  assert_config_registers_package_name):
        check(meta)
    assert_no_typos(str(RECIPE))
    assert meta.spec == "2"
    assert meta.programs == ["bombardier"]
    assert set(meta.platforms) == {"linux", "macosx", "windows"}


@pytest.mark.static
def test_official_resource_matrix():
    output = run_lua(r'''
function import() end
assert(loadfile(arg[1]))()
assert(package.licenses[1] == "MIT")
assert(#package.archs == 2)
assert(package.archs[1] == "x86_64" and package.archs[2] == "aarch64")
for platform, resources in pairs(package.xpm) do
    assert(resources.latest.ref == "2.0.2")
    local version = resources[resources.latest.ref]
    for arch, hash in pairs(version.sha256) do
        local url = resources.source:gsub("%${version}", resources.latest.ref)
            :gsub("%${arch_alias}", version.arch_alias[arch])
        print(platform .. "\t" .. arch .. "\t" .. hash .. "\t" .. url)
    end
end
''')
    observed = {}
    for line in output.splitlines():
        platform, arch, digest, url = line.split("\t")
        upstream_os = {"linux": "linux", "macosx": "darwin", "windows": "windows"}[platform]
        upstream_arch = {"x86_64": "amd64", "aarch64": "arm64"}[arch]
        suffix = ".exe" if platform == "windows" else ""
        assert url == ("https://github.com/codesenberg/bombardier/releases/download/"
                       f"v2.0.2/bombardier-{upstream_os}-{upstream_arch}{suffix}")
        observed[platform, arch] = digest
    assert observed == HASHES


@pytest.mark.static
def test_raw_install_and_missing_payload():
    run_lua(r'''
function import() end
assert(loadfile(arg[1]))()
payload = assert(loadfile(arg[2]))()
local root = "/isolated/bombardier"
local source, files, moved, chmod, discard
pkginfo = {
    name = function() return "bombardier" end,
    install_dir = function() return root end,
    install_file = function() return source end,
}
fs = { mkdir_p = function(dir) assert(dir == root) end }
os.isfile = function(file) return files[file] == true end
os.mv = function(src, dst)
    assert(src == source and files[src])
    files[src] = nil
    if not discard then files[dst] = true end
    moved = dst
end
system = { exec = function(cmd)
    assert(cmd == 'chmod +x "' .. root .. '/bombardier"')
    chmod = true
end }
xvm = {
    add = function(name, opt) assert(name == "bombardier" and opt.bindir == root) end,
    remove = function(name) assert(name == "bombardier") end,
}
for _, platform in ipairs({"linux", "darwin", "windows"}) do
    for _, arch in ipairs({"amd64", "arm64"}) do
        local windows = platform == "windows"
        local exe = windows and "bombardier.exe" or "bombardier"
        source = "/cache/bombardier-" .. platform .. "-" .. arch .. (windows and ".exe" or "")
        files, moved, chmod, discard = {}, nil, false, false
        assert(not installed())
        local ok, err = pcall(install)
        assert(not ok and tostring(err):find("downloaded binary is missing", 1, true))
        files[source] = true
        assert(install() and installed() and config() and uninstall())
        assert(moved == root .. "/" .. exe and chmod == not windows)
        files[root .. "/" .. exe] = nil
        assert(not installed())
        files[source], discard = true, true
        ok, err = pcall(install)
        assert(not ok and tostring(err):find("files missing", 1, true))
        assert(tostring(err):find(exe, 1, true))
    end
end
''')


@pytest.mark.isolation
def test_subos_compliance():
    for check in (assert_no_bashrc_modification, assert_no_direct_path_modification,
                  assert_no_direct_pkg_manager, assert_no_exec_xvm, assert_uses_new_api):
        check(str(RECIPE))
    source = RECIPE.read_text()
    assert set(re.findall(r'import\("([^"]+)"\)', source)) == {
        "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.system",
        "xim.libxpkg.xvm", "xim.pkgindex.payload",
    }
    assert not re.search(r'\b(?:path\.|os\.(?:host|curdir|execv)\(|is_host\(|raise\()', source)


@pytest.mark.index
def test_register_and_search(tmp_path):
    env = dict(os.environ, XLINGS_HOME=str(tmp_path / "xlings"))
    run_xlings("config", "--add-xpkg", str(RECIPE), env=env)
    assert under_test("bombardier", home=env["XLINGS_HOME"]) in run_xlings("search", "bombardier", env=env)


@pytest.mark.lifecycle
def test_install():
    run_xlings("config", "--add-xpkg", str(RECIPE))
    assert "bombardier" in run_xlings("search", "bombardier")
    run_xlings("install", under_test("bombardier", VERSION), "--yes")
    assert bombardier_binary().is_file()
    payloads = Path(xlings_home()) / "data/xpkgs"
    assert any(payloads.glob(f"*-x-bombardier/*/bombardier{EXE}"))


@pytest.mark.verify
def test_version():
    result = subprocess.run([str(bombardier_binary()), "--version"], text=True,
                            capture_output=True, check=True, timeout=15)
    # v2.0.2's official binaries omit the build-time version injection; the
    # release identity is instead pinned by the six downloaded SHA256 values.
    output = result.stdout + result.stderr
    if VERSION == "2.0.2":
        assert re.fullmatch(
            r"bombardier version unspecified (?:linux|darwin|windows)/(?:amd64|arm64)\s*",
            output,
        ), output
    else:
        assert f"bombardier version {VERSION}" in output


@pytest.mark.verify
@pytest.mark.parametrize("client", ["--fasthttp", "--http1"])
def test_tiny_loopback_benchmark(client):
    received = []
    body = b"bombardier-offline-smoke"

    class Handler(BaseHTTPRequestHandler):
        protocol_version = "HTTP/1.1"

        def do_POST(self):
            content = self.rfile.read(int(self.headers.get("Content-Length", "0")))
            received.append((self.path, content, self.headers.get("X-Xpkg-Test")))
            self.send_response(200)
            self.send_header("Content-Length", "2")
            self.end_headers()
            self.wfile.write(b"ok")

        def log_message(self, *_args):
            pass

    with ThreadingHTTPServer(("127.0.0.1", 0), Handler) as server:
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()
        url = f"http://127.0.0.1:{server.server_port}/xpkg-smoke"
        try:
            result = subprocess.run(
                [str(bombardier_binary()), client, "-c", "1", "-n", "4", "-t", "2s",
                 "-m", "POST", "-b", body.decode(), "-H", "X-Xpkg-Test: bombardier",
                 "-p", "r", "-o", "json", url],
                capture_output=True, text=True, check=True, timeout=15,
            )
        finally:
            server.shutdown()
            thread.join(timeout=5)
    report = json.loads(result.stdout)
    assert report["spec"]["numberOfRequests"] == 4
    assert report["spec"]["url"] == url
    assert report["result"]["req2xx"] == 4
    for key in ("req1xx", "req3xx", "req4xx", "req5xx", "others"):
        assert report["result"][key] == 0
    assert not report["result"].get("errors")
    assert received == [("/xpkg-smoke", body, "bombardier")] * 4


@pytest.mark.lifecycle
def test_uninstall():
    shim = bombardier_binary()
    run_xlings("remove", under_test("bombardier"), "--yes")
    assert not os.path.lexists(shim)
    payloads = Path(xlings_home()) / "data/xpkgs"
    assert not any(payloads.glob(f"*-x-bombardier/*/bombardier{EXE}"))
