"""Tests for the official dnsproxy release package."""
import os
from pathlib import Path
import re
import shutil
import socket
import subprocess
import threading
import time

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

PKG = "dnsproxy"
PKG_FILE = "pkgs/d/dnsproxy.lua"
VERSION = "0.86.0"
REPO = Path(__file__).resolve().parents[2]

ASSETS = {
    "linux": {
        "x86_64": ("dnsproxy-linux-amd64-v0.86.0.tar.gz", "17ac43f76ebfcedf547c663f6f31aa70e68b8eb6fc41d2fc37d3bfe21a2ced66"),
        "aarch64": ("dnsproxy-linux-arm64-v0.86.0.tar.gz", "eda840d39da0c2777ea2431d3d73407e813e3fc0e411bfe256a9fb4b97d08247"),
    },
    "macosx": {
        "x86_64": ("dnsproxy-darwin-amd64-v0.86.0.tar.gz", "14bbc3f9f561d0a2483ce402bc4510767086f0d60bf32d0a4213d53d1538457d"),
        "aarch64": ("dnsproxy-darwin-arm64-v0.86.0.tar.gz", "5964db3a45d39df4e41f74907f50657a80907c514355f9ad75b9666e3431d277"),
    },
    "windows": {
        "x86_64": ("dnsproxy-windows-amd64-v0.86.0.zip", "dedc186ddd4b96bf92474f91d972f67da0824e0141d09e3102fd96db9f8a0dbc"),
        "aarch64": ("dnsproxy-windows-arm64-v0.86.0.zip", "5e65305b3a45919fb766f547cc1ec728df818702a01c8afd6f1e9192afc84cb6"),
    },
}


def _run_lua(script, *args):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter is unavailable")
    result = subprocess.run(
        [lua, "-", *args], input=script, text=True,
        capture_output=True, cwd=REPO, timeout=15,
    )
    assert result.returncode == 0, result.stdout + result.stderr
    return result.stdout


def _shim():
    suffix = ".exe" if os.name == "nt" else ""
    base = Path(xlings_home()) / "subos"
    for subos in (os.environ.get("XLINGS_TEST_SUBOS", "current"), "default"):
        candidate = base / subos / "bin" / (PKG + suffix)
        if candidate.is_file():
            return candidate
    pytest.fail(f"Missing isolated {PKG} shim under {base}")


def _free_port(sock_type=socket.SOCK_DGRAM):
    with socket.socket(socket.AF_INET, sock_type) as sock:
        sock.bind(("127.0.0.1", 0))
        return sock.getsockname()[1]


def _dns_stub(stop, ready, port):
    with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as sock:
        sock.bind(("127.0.0.1", port))
        sock.settimeout(0.2)
        ready.set()
        while not stop.is_set():
            try:
                query, addr = sock.recvfrom(4096)
            except socket.timeout:
                continue
            if len(query) < 12:
                continue
            question_end = 12
            while question_end < len(query) and query[question_end] != 0:
                question_end += 1 + query[question_end]
            question_end += 5
            question = query[12:question_end]
            answer = (b"\xc0\x0c\x00\x01\x00\x01\x00\x00\x00\x3c\x00\x04"
                      b"\x7f\x00\x00\x01")
            response = query[:2] + b"\x81\x80" + query[4:6] + b"\x00\x01\x00\x00\x00\x00" + question + answer
            sock.sendto(response, addr)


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
        for platform in ASSETS:
            assert_platform_supported(meta, platform)
        assert meta.programs == [PKG]
        assert meta.has_installed and meta.has_install and meta.has_config and meta.has_uninstall

    @pytest.mark.static
    def test_verified_release_matrix(self):
        _run_lua(
            r'''
import = function() return {} end
dofile(arg[1])
local expected = {
    linux = {
        x86_64 = {"dnsproxy-linux-amd64-v0.86.0.tar.gz", "17ac43f76ebfcedf547c663f6f31aa70e68b8eb6fc41d2fc37d3bfe21a2ced66"},
        aarch64 = {"dnsproxy-linux-arm64-v0.86.0.tar.gz", "eda840d39da0c2777ea2431d3d73407e813e3fc0e411bfe256a9fb4b97d08247"},
    },
    macosx = {
        x86_64 = {"dnsproxy-darwin-amd64-v0.86.0.tar.gz", "14bbc3f9f561d0a2483ce402bc4510767086f0d60bf32d0a4213d53d1538457d"},
        aarch64 = {"dnsproxy-darwin-arm64-v0.86.0.tar.gz", "5964db3a45d39df4e41f74907f50657a80907c514355f9ad75b9666e3431d277"},
    },
    windows = {
        x86_64 = {"dnsproxy-windows-amd64-v0.86.0.zip", "dedc186ddd4b96bf92474f91d972f67da0824e0141d09e3102fd96db9f8a0dbc"},
        aarch64 = {"dnsproxy-windows-arm64-v0.86.0.zip", "5e65305b3a45919fb766f547cc1ec728df818702a01c8afd6f1e9192afc84cb6"},
    },
}
assert(package.spec == "2")
assert(package.ci and package.ci.mirror == true)
for platform, arches in pairs(expected) do
    local section = assert(package.xpm[platform])
    assert(section.latest.ref == "0.86.0")
    local entry = assert(section["0.86.0"])
    for arch, expected_asset in pairs(arches) do
        local resource = assert(entry[arch])
        assert(resource.url == "https://github.com/AdguardTeam/dnsproxy/releases/download/v0.86.0/" .. expected_asset[1])
        assert(resource.sha256 == expected_asset[2])
        assert(#resource.sha256 == 64 and resource.sha256:match("^%x+$"))
    end
end
''', PKG_FILE)

    @pytest.mark.static
    @pytest.mark.skipif(os.name == "nt", reason="POSIX filesystem adapter exercises Windows archive paths")
    @pytest.mark.parametrize("platform,backslashes", [
        ("windows-amd64", True), ("windows-amd64", False), ("linux-amd64", False),
    ])
    def test_archive_directory_boundaries(self, tmp_path, platform, backslashes):
        cache = tmp_path / "dnsproxy-darwin-arm64-vold" / "download cache"
        extracted = cache / platform
        extracted.mkdir(parents=True)
        executable = "dnsproxy.exe" if platform.startswith("windows-") else "dnsproxy"
        files = (executable, "LICENSE", "config.dist.yaml", "README.md")
        for name in files:
            (extracted / name).write_text(name, encoding="utf-8")
        extension = ".zip" if platform.startswith("windows-") else ".tar.gz"
        archive = str(cache / ("dnsproxy-" + platform + "-v0.86.0" + extension))
        if backslashes:
            archive = archive.replace("/", "\\")
        destination = tmp_path / "installed payload"
        _run_lua(r'''
import = function() end
os.host = function() return "linux" end
local function execute(command)
    local ok = os.execute(command)
    assert(ok == true or ok == 0, command)
end
system = {exec = execute}
shell = assert(loadfile("libs/shell.lua"))()
os.isdir = function(path)
    local ok = os.execute("test -d " .. shell.quote(path))
    return ok == true or ok == 0
end
os.isfile = function(path)
    local file = io.open(path, "rb")
    if file then file:close(); return true end
    return false
end
os.tryrm = function(path) execute("rm -rf " .. shell.quote(path)) end
os.mv = function(src, dst) execute("mv " .. shell.quote(src) .. " " .. shell.quote(dst)) end
fs = {mkdir_p = function(path) execute("mkdir -p " .. shell.quote(path)) end}
log = {info = function() end}
pkginfo = {
    install_file = function() return arg[2] end,
    install_dir = function() return arg[3] end,
    name = function() return "dnsproxy" end,
}
payload = assert(loadfile("libs/payload.lua"))()
dofile(arg[1])
assert(install())
assert(installed())
''', PKG_FILE, archive, destination)
        for name in files:
            assert (destination / name).read_text(encoding="utf-8") == name
        assert not extracted.exists()


class TestIsolation:
    @pytest.mark.isolation
    @pytest.mark.parametrize("check", [
        assert_no_exec_xvm,
        assert_no_bashrc_modification,
        assert_no_direct_path_modification,
        assert_uses_new_api,
        assert_no_direct_pkg_manager,
    ])
    def test_standard_policies(self, check):
        check(PKG_FILE)

    @pytest.mark.isolation
    def test_no_system_dns_or_service_mutation(self):
        source = (REPO / PKG_FILE).read_text(encoding="utf-8")
        assert not re.search(r"resolv\.conf|systemctl|service-install|sc\.exe|netsh", source)
        assert set(re.findall(r'import\("([^"]+)"\)', source)) <= {
            "xim.libxpkg.pkginfo", "xim.libxpkg.xvm", "xim.pkgindex.payload",
        }


class TestIndex:
    @pytest.mark.index
    def test_registration(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test(PKG, os.environ.get("XLINGS_TEST_VERSION", VERSION)), timeout=120)


class TestVerify:
    @pytest.mark.verify
    def test_payload_and_version(self):
        shim = _shim()
        result = subprocess.run([str(shim), "--version"], capture_output=True, text=True, timeout=15)
        output = result.stdout + result.stderr
        assert result.returncode == 0, output
        assert VERSION in output
        version_result = subprocess.run([str(shim), "--help"], capture_output=True, text=True, timeout=15)
        help_output = version_result.stdout + version_result.stderr
        assert version_result.returncode == 0, help_output
        assert "--config-path" in help_output and "--upstream" in help_output

    @pytest.mark.verify
    @skip_if_not("linux")
    def test_local_stub_dns_query(self):
        shim = _shim()
        upstream_port = _free_port()
        proxy_port = _free_port(socket.SOCK_STREAM)
        stop = threading.Event()
        ready = threading.Event()
        stub = threading.Thread(target=_dns_stub, args=(stop, ready, upstream_port), daemon=True)
        stub.start()
        assert ready.wait(5)
        proc = subprocess.Popen(
            [str(shim), "-l", "127.0.0.1", "-p", str(proxy_port),
             "-u", f"127.0.0.1:{upstream_port}", "--hosts-file-enabled=false",
             "--timeout=2s"],
            stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True,
        )
        try:
            deadline = time.time() + 10
            query_sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
            query_sock.settimeout(0.5)
            query = (b"\x12\x34\x01\x00\x00\x01\x00\x00\x00\x00\x00\x00"
                     b"\x07example\x04test\x00\x00\x01\x00\x01")
            response = None
            while time.time() < deadline:
                if proc.poll() is not None:
                    stdout, stderr = proc.communicate(timeout=2)
                    pytest.fail(f"dnsproxy exited early: {stdout}{stderr}")
                try:
                    query_sock.sendto(query, ("127.0.0.1", proxy_port))
                    response, _ = query_sock.recvfrom(4096)
                    break
                except (ConnectionRefusedError, socket.timeout):
                    time.sleep(0.1)
            query_sock.close()
            assert response is not None, "dnsproxy did not answer a local DNS query"
            assert response[:2] == b"\x12\x34"
            assert response[-4:] == b"\x7f\x00\x00\x01"
        finally:
            stop.set()
            proc.terminate()
            try:
                proc.wait(timeout=5)
            except subprocess.TimeoutExpired:
                proc.kill()
                proc.wait(timeout=5)
