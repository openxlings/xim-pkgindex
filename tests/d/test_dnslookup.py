"""Metadata, isolation, and offline DNS resolution through the installed shim."""
import json
import os
from pathlib import Path
import re
import shutil
import socket
import struct
import subprocess
import threading

import pytest

from tests.lib.xpkg_parser import parse_xpkg
from tests.lib.assertions import (
    assert_required_fields,
    assert_valid_spec,
    assert_valid_type,
    assert_no_typos,
    assert_config_registers_package_name,
    assert_valid_xvm_node_kinds,
    assert_no_exec_xvm,
    assert_no_bashrc_modification,
    assert_no_direct_path_modification,
    assert_uses_new_api,
    assert_no_direct_pkg_manager,
    assert_xvm_registered,
)
from tests.lib.platform_utils import under_test, xlings_home

PKG = "dnslookup"
PKG_FILE = "pkgs/d/dnslookup.lua"
VERSION = "1.12.0"
REPO = Path(__file__).resolve().parents[2]


def _run_xlings(*args):
    suffix = ".exe" if os.name == "nt" else ""
    binary = Path(xlings_home()) / "bin" / ("xlings" + suffix)
    command = str(binary) if binary.is_file() else shutil.which("xlings")
    assert command, "xlings is required for index and lifecycle checks"
    result = subprocess.run(
        [command, *args], capture_output=True, text=True, encoding="utf-8",
        errors="replace", timeout=180,
    )
    output = result.stdout + result.stderr
    assert result.returncode == 0 and "[error]" not in output.lower(), output
    return output


def _run_dnslookup(*args, env=None):
    suffix = ".exe" if os.name == "nt" else ""
    base = Path(xlings_home()) / "subos"
    subos = os.environ.get("XLINGS_TEST_SUBOS", "current")
    bindir = base / subos / "bin"
    if not bindir.is_dir() and subos == "current":
        bindir = base / "default" / "bin"
    shim = bindir / (PKG + suffix)
    assert shim.is_file(), f"Missing installed shim: {shim}"
    result = subprocess.run(
        [str(shim), *args], capture_output=True, text=True, encoding="utf-8",
        errors="replace", env=env, timeout=15,
    )
    assert result.returncode == 0, result.stdout + result.stderr
    return result.stdout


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
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)

    @pytest.mark.static
    def test_supported_resource_matrix(self, meta):
        assert set(meta.platforms) == {"linux", "macosx", "windows"}
        lua = shutil.which("lua5.4") or shutil.which("lua")
        assert lua, "Lua is required to evaluate the resource matrix"
        subprocess.run(
            [lua, "-", PKG_FILE], cwd=REPO, check=True, capture_output=True,
            text=True, input=r'''
import = function() end
dofile(arg[1])
for _, platform in ipairs({"linux", "macosx", "windows"}) do
    local p = assert(package.xpm[platform])
    local version = assert(p.latest.ref)
    local entry = assert(p[version])
    local archs = platform == "windows" and {"x86_64"} or {"x86_64", "aarch64"}
    local count = 0
    for _ in pairs(entry.sha256) do count = count + 1 end
    assert(count == #archs)
    for _, arch in ipairs(archs) do
        local hash = assert(entry.sha256[arch])
        assert(#hash == 64 and hash:match("^%x+$"))
        local url = p.source:gsub("%${version}", version):gsub("%${arch_alias}", entry.arch_alias[arch])
        local auto = package.extensions.autoupdate.resources.GLOBAL.url[platform][arch]
        assert(auto:gsub("%${tag}", "v" .. version) == url)
    end
end
''',
        )


class TestIsolation:
    @pytest.mark.isolation
    def test_isolated_hooks(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        src = (REPO / PKG_FILE).read_text(encoding="utf-8")
        assert set(re.findall(r'import\("([^"]+)"\)', src)) <= {
            "xim.libxpkg.pkginfo", "xim.libxpkg.xvm", "xim.pkgindex.payload",
        }
        assert not re.search(r'\b(?:path\.|is_host\(|os\.host\(|raise\()', src)


class TestIndex:
    @pytest.mark.index
    def test_register(self):
        _run_xlings("config", "--add-xpkg", str(REPO / PKG_FILE), "--agent")


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        out = _run_xlings("install", under_test(PKG), "--yes", "--agent")
        assert "installed" in out.lower(), out


class TestVerify:
    @pytest.mark.verify
    def test_version(self):
        expected = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        assert f"dnslookup v{expected}" in _run_dnslookup("--version")

    @pytest.mark.verify
    def test_xvm_registered(self, monkeypatch):
        if not os.environ.get("XLINGS_TEST_SUBOS"):
            monkeypatch.setenv("XLINGS_TEST_SUBOS", "current")
        assert_xvm_registered(PKG)

    @pytest.mark.verify
    def test_offline_udp_lookup(self):
        # Port zero gives a private high port; the reserved .test name and TEST-NET
        # address cannot accidentally pass by resolving a real public record.
        requests = []
        errors = []
        stop = threading.Event()
        with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as server:
            server.bind(("127.0.0.1", 0))
            server.settimeout(0.1)

            def respond():
                try:
                    while not stop.is_set():
                        try:
                            query, client = server.recvfrom(4096)
                        except socket.timeout:
                            continue
                        end = 12
                        labels = []
                        while query[end]:
                            length = query[end]
                            labels.append(query[end + 1:end + 1 + length].decode("ascii"))
                            end += length + 1
                        end += 1
                        qtype, qclass = struct.unpack_from("!HH", query, end)
                        end += 4
                        requests.append((".".join(labels), qtype, qclass))
                        answer = b"\xc0\x0c" + struct.pack("!HHIH", 1, 1, 60, 4)
                        answer += socket.inet_aton("192.0.2.42")
                        header = query[:2] + struct.pack("!HHHHH", 0x8180, 1, 1, 0, 0)
                        server.sendto(header + query[12:end] + answer, client)
                except Exception as exc:
                    errors.append(exc)

            thread = threading.Thread(target=respond, name="dnslookup-test-responder")
            thread.start()
            try:
                env = {**os.environ, "JSON": "1", "RRTYPE": "A", "CLASS": "IN"}
                result = json.loads(_run_dnslookup(
                    "xlings.test", f"127.0.0.1:{server.getsockname()[1]}", env=env,
                ))
            finally:
                stop.set()
                thread.join(timeout=2)
            assert not thread.is_alive(), "DNS responder did not stop"
            assert not errors, errors
        assert requests and all(q == ("xlings.test", 1, 1) for q in requests)
        assert result["Rcode"] == 0
        assert result["Question"] == [{"Name": "xlings.test.", "Qtype": 1, "Qclass": 1}]
        assert [(a["Hdr"]["Name"], a["Hdr"]["Rrtype"], a["A"]) for a in result["Answer"]] == [
            ("xlings.test.", 1, "192.0.2.42"),
        ]
