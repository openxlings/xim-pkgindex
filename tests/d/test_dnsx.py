"""dnsx metadata, isolation, and loopback-only DNS verification."""
import os
from pathlib import Path
import re
import shutil
import socket
import struct
import subprocess
import threading

import pytest

from tests.lib.assertions import (
    assert_config_registers_package_name, assert_no_bashrc_modification,
    assert_no_direct_path_modification, assert_no_direct_pkg_manager,
    assert_no_exec_xvm, assert_no_typos, assert_required_fields,
    assert_uses_new_api, assert_valid_spec, assert_valid_type,
    assert_valid_xvm_node_kinds, assert_xvm_registered,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG_FILE = "pkgs/d/dnsx.lua"
VERSION = "1.3.1"
REPO = Path(__file__).resolve().parents[2]


def _xlings(*args):
    suffix = ".exe" if os.name == "nt" else ""
    binary = Path(xlings_home()) / "bin" / ("xlings" + suffix)
    command = str(binary) if binary.is_file() else shutil.which("xlings")
    assert command, "xlings is required"
    result = subprocess.run([command, *args], capture_output=True, text=True,
                            encoding="utf-8", errors="replace", timeout=180)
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
        assert meta.programs == ["dnsx"]

    @pytest.mark.static
    def test_verified_resource_matrix(self, meta):
        assert set(meta.platforms) == {"linux", "macosx", "windows"}
        lua = shutil.which("lua5.4") or shutil.which("lua")
        if not lua:
            pytest.skip("Lua interpreter unavailable")
        subprocess.run([lua, "-", PKG_FILE, VERSION], input='''
import = function() end
dofile(arg[1])
local auto = package.extensions.autoupdate
assert(auto.source == package.repo .. "/releases")
assert(auto.resources.GLOBAL.required == true and auto.resources.CN == nil)
local counts = {linux = 2, macosx = 2, windows = 1}
for platform, expected in pairs(counts) do
    local section = package.xpm[platform]
    assert(section.latest.ref == arg[2] and section.deps == nil)
    local entry = section[arg[2]]
    local n = 0
    for arch, hash in pairs(entry.sha256) do
        assert(arch == "x86_64" or (platform ~= "windows" and arch == "aarch64"))
        assert(#hash == 64 and hash:match("^%x+$"))
        local url = section.source:gsub("%${version}", arg[2])
            :gsub("%${arch_alias}", assert(entry.arch_alias[arch]))
        local update = auto.resources.GLOBAL.url[platform][arch]
            :gsub("%${tag}", "v" .. arg[2]):gsub("%${version}", arg[2])
        assert(url == update)
        n = n + 1
    end
    assert(n == expected)
end
''', capture_output=True, text=True, check=True, cwd=REPO)


class TestIsolation:
    @pytest.mark.isolation
    def test_isolated_hooks(self, meta):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        assert set(meta.imports) <= {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.xvm",
            "xim.pkgindex.payload", "xim.pkgindex.shell",
        }
        assert not re.search(r"\b(?:path\.|is_host\(|os\.host\(|raise\()", meta.raw_content)


class TestIndex:
    @pytest.mark.index
    def test_register(self):
        _xlings("config", "--add-xpkg", str(REPO / PKG_FILE))


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        _xlings("install", under_test("dnsx"), "-y")
        suffix = ".exe" if os.name == "nt" else ""
        store = Path(xlings_home()) / "data" / "xpkgs"
        payloads = list(store.glob("*-x-dnsx/*/dnsx" + suffix))
        assert payloads, "Install did not produce the dnsx binary"
        assert any((p.parent / "LICENSE.md").is_file() and
                   (p.parent / "README.md").is_file() for p in payloads)


@pytest.fixture
def program():
    suffix = ".exe" if os.name == "nt" else ""
    for name in (os.environ.get("XLINGS_TEST_SUBOS", "current"), "default"):
        shim = Path(xlings_home()) / "subos" / name / "bin" / ("dnsx" + suffix)
        if shim.is_file():
            return shim
    pytest.fail("dnsx shim was not created")


def _run(program, tmp_path, *args, input=None):
    # Keep upstream CLI-created config/cache inside this disposable test dir.
    env = dict(os.environ, HOME=str(tmp_path), USERPROFILE=str(tmp_path),
               XDG_CONFIG_HOME=str(tmp_path / "config"), XDG_CACHE_HOME=str(tmp_path / "cache"))
    result = subprocess.run([str(program), "-duc", *args], input=input,
                            cwd=tmp_path, env=env, capture_output=True,
                            text=True, timeout=20)
    assert result.returncode == 0, result.stdout + result.stderr
    return result.stdout + result.stderr


class TestVerify:
    @pytest.mark.verify
    def test_version_and_help(self, program, tmp_path):
        assert os.environ.get("XLINGS_TEST_VERSION", VERSION) in _run(program, tmp_path, "-version")
        help_text = _run(program, tmp_path, "-h")
        assert "-disable-update-check" in help_text and "-resolver" in help_text

    @pytest.mark.verify
    def test_loopback_dns(self, program, tmp_path):
        # A tiny authoritative fixture; no public DNS, ASN/CDN, or update calls.
        stop = threading.Event()
        questions = []
        with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as server:
            server.bind(("127.0.0.1", 0))
            server.settimeout(0.1)

            def respond():
                while not stop.is_set():
                    try:
                        data, address = server.recvfrom(4096)
                    except socket.timeout:
                        continue
                    offset = 12
                    labels = []
                    while data[offset]:
                        length = data[offset]
                        labels.append(data[offset + 1:offset + 1 + length].decode("ascii"))
                        offset += length + 1
                    end = offset + 5
                    questions.append(".".join(labels))
                    # Preserve ID/question; one documentation-range IPv4 answer.
                    header = data[:2] + struct.pack("!HHHHH", 0x8180, 1, 1, 0, 0)
                    answer = struct.pack("!HHHIH", 0xC00C, 1, 1, 60, 4) + socket.inet_aton("192.0.2.42")
                    server.sendto(header + data[12:end] + answer, address)

            worker = threading.Thread(target=respond, daemon=True)
            worker.start()
            try:
                output = _run(program, tmp_path, "-silent", "-a", "-ro", "-t", "1",
                              "-retry", "1", "-timeout", "1s", "-r",
                              f"127.0.0.1:{server.getsockname()[1]}", input="fixture.test\n")
            finally:
                stop.set()
                worker.join(timeout=2)
            assert questions and set(questions) == {"fixture.test"}
            assert output.strip() == "192.0.2.42"

    @pytest.mark.verify
    def test_registered(self):
        assert_xvm_registered("dnsx")
