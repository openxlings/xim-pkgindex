"""MosDNS resources, payload integrity, and offline UDP/TCP DNS through its shim."""
import os
from pathlib import Path
import re
import shutil
import signal
import socket
import struct
import subprocess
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
    assert_required_fields,
    assert_uses_new_api,
    assert_valid_spec,
    assert_valid_type,
    assert_valid_xvm_node_kinds,
    assert_xim_add_succeeds,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "mosdns"
PKG_FILE = "pkgs/m/mosdns.lua"
VERSION = "5.3.4"
ROOT = Path(__file__).resolve().parents[2]


def _lua(script, *args):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter is unavailable")
    subprocess.run([lua, "-", PKG_FILE, *args], input=script, text=True,
                   capture_output=True, check=True, cwd=ROOT, timeout=15)


@pytest.mark.static
def test_metadata():
    meta = parse_xpkg(PKG_FILE)
    assert_required_fields(meta)
    assert_valid_spec(meta)
    assert_valid_type(meta)
    assert_valid_xvm_node_kinds(meta)
    assert_config_registers_package_name(meta)
    assert_no_typos(PKG_FILE)
    assert meta.programs == [PKG]


@pytest.mark.static
def test_resource_matrix_matches_updater():
    _lua(r'''
import = function() end
dofile(arg[1])
assert(package.spec == "2" and package.xvm_enable and package.ci.mirror)
assert(#package.licenses == 1 and package.licenses[1] == "GPL-3.0-or-later")
local auto = package.extensions.autoupdate
assert(auto.source == package.repo .. "/releases" and auto.resources.CN == nil)
local count = 0
for platform, upstream in pairs({linux="linux", macosx="darwin", windows="windows"}) do
    local section = assert(package.xpm[platform])
    local version = section.latest.ref
    local entry = assert(section[version])
    assert(version == "5.3.4" and section.deps == nil)
    local expected_arches = platform == "windows" and {x86_64="amd64"}
        or {x86_64="amd64", aarch64="arm64"}
    for arch, alias in pairs(expected_arches) do
        assert(entry.arch_alias[arch] == alias)
        local digest = assert(entry.sha256[arch])
        assert(#digest == 64 and digest:match("^[0-9a-f]+$"))
        local resolved = section.source:gsub("%${version}", version):gsub("%${arch_alias}", alias)
        assert(resolved == package.repo .. "/releases/download/v" .. version .. "/mosdns-" .. upstream .. "-" .. alias .. ".zip")
        assert(auto.resources.GLOBAL.url[platform][arch]:gsub("%${tag}", "v" .. version) == resolved)
        count = count + 1
    end
    for arch in pairs(entry.sha256) do assert(expected_arches[arch]) end
    for arch in pairs(auto.resources.GLOBAL.url[platform]) do assert(expected_arches[arch]) end
end
assert(count == 5)
''')


@pytest.mark.static
@pytest.mark.parametrize("platform", ["linux", "darwin", "windows"])
def test_hooks_reject_incomplete_payload(platform):
    _lua(r'''
import = function() end
winpath = dofile("libs/winpath.lua")
payload = dofile("libs/payload.lua")
dofile(arg[1])
local win = arg[2] == "windows"
local dir = win and "C:/isolated home/pkg" or "/isolated home/pkg"
local parent = win and "C:/cache" or "/cache"
local archive = parent .. "/mosdns-" .. arg[2] .. "-amd64.zip"
local exe = win and "mosdns.exe" or "mosdns"
local names = {exe, "LICENSE", "README.md", "config.yaml"}
local files, adds, removes = {}, {}, {}
local extracts = true
pkginfo = {
    name = function() return "mosdns" end,
    install_file = function() return archive end,
    install_dir = function() return dir end,
}
os.isfile = function(p) return files[p] == true end
os.isdir = function() return false end
os.host = function() return win and "windows" or "linux" end
os.getenv = function() return "C:/Windows" end
os.tryrm = function(p)
    for f in pairs(files) do
        if f:sub(1, #p + 1) == p .. "/" then files[f] = nil end
    end
end
os.mv = function(src, dst)
    assert(files[src], "moving missing file: " .. src)
    files[src], files[dst] = nil, true
end
fs = {mkdir_p = function() end}
log = {info = function() end}
system = {exec = function(command)
    if win then
        assert(command:find("C:\\Windows\\System32\\tar.exe", 1, true) == 1)
        if extracts then
            for _, f in ipairs(names) do files[dir .. "/" .. f] = true end
        end
    else
        assert(command == 'chmod +x "' .. dir .. '/mosdns"')
    end
end}
xvm = {
    add = function(name, opt) adds[#adds + 1] = {name, opt} end,
    remove = function(name) removes[#removes + 1] = name end,
}
assert(not installed())
for _, f in ipairs(names) do files[parent .. "/" .. f] = true end
assert(install() and installed())
for _, f in ipairs(names) do
    files[dir .. "/" .. f] = nil
    assert(not installed(), "accepted missing " .. f)
    files[dir .. "/" .. f] = true
end
assert(config() and #adds == 1 and adds[1][1] == "mosdns" and adds[1][2].bindir == dir)
assert(uninstall() and #removes == 1 and removes[1] == "mosdns")
files, extracts = {}, false
local ok, err = pcall(install)
assert(not ok and tostring(err):find(exe, 1, true), "empty extraction must fail naming executable")
''', platform)


@pytest.mark.isolation
def test_isolated_hooks():
    for check in (assert_no_exec_xvm, assert_no_bashrc_modification,
                  assert_no_direct_path_modification, assert_no_direct_pkg_manager,
                  assert_uses_new_api):
        check(PKG_FILE)
    meta = parse_xpkg(PKG_FILE)
    assert set(meta.imports) <= {
        "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.system",
        "xim.libxpkg.xvm", "xim.pkgindex.payload",
    }
    assert not re.search(r"\b(?:path\.|os\.host\(|is_host\(|raise\(|core\.)", meta.raw_content)


@pytest.mark.index
def test_index_registration():
    assert_xim_add_succeeds(PKG_FILE)


@pytest.mark.lifecycle
def test_install():
    assert_install_succeeds(under_test(PKG), timeout=180)


def _shim():
    exe = PKG + (".exe" if os.name == "nt" else "")
    shim = Path(xlings_home()) / "subos" / os.environ.get("XLINGS_TEST_SUBOS", "current") / "bin" / exe
    assert shim.is_file(), f"Missing isolated mosdns shim: {shim}"
    return shim


def _environment(work):
    env = os.environ.copy()
    for key in ("HOME", "USERPROFILE", "APPDATA", "LOCALAPPDATA", "XDG_CONFIG_HOME",
                "XDG_DATA_HOME", "XDG_CACHE_HOME"):
        target = work / key.lower()
        target.mkdir()
        env[key] = str(target)
    return env


@pytest.mark.verify
def test_version(tmp_path):
    result = subprocess.run([str(_shim()), "version"], env=_environment(tmp_path),
                            cwd=tmp_path, capture_output=True, text=True, timeout=15)
    assert result.returncode == 0, result.stdout + result.stderr
    assert os.environ.get("XLINGS_TEST_VERSION", VERSION) in result.stdout + result.stderr


@pytest.fixture
def dns_server(tmp_path):
    # Reserve an unprivileged ephemeral port in both namespaces before starting.
    with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as tcp, \
            socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as udp:
        tcp.bind(("127.0.0.1", 0))
        port = tcp.getsockname()[1]
        assert port > 1024
        udp.bind(("127.0.0.1", port))
    config = tmp_path / "config.yaml"
    original = f'''log:
  level: info
plugins:
  - tag: local_hosts
    type: hosts
    args:
      entries:
        - "offline.example.test 192.0.2.42"
  - tag: main
    type: sequence
    args:
      - exec: $local_hosts
  - tag: udp
    type: udp_server
    args:
      entry: main
      listen: 127.0.0.1:{port}
  - tag: tcp
    type: tcp_server
    args:
      entry: main
      listen: 127.0.0.1:{port}
'''
    config.write_text(original, encoding="utf-8")
    env = _environment(tmp_path)
    with (tmp_path / "mosdns.log").open("w+", encoding="utf-8") as log:
        process = subprocess.Popen(
            [str(_shim()), "start", "-c", str(config), "-d", str(tmp_path)],
            cwd=tmp_path, env=env, stdin=subprocess.DEVNULL, stdout=log,
            stderr=subprocess.STDOUT,
            creationflags=subprocess.CREATE_NEW_PROCESS_GROUP if os.name == "nt" else 0,
        )
        try:
            deadline = time.monotonic() + 15
            while True:
                if process.poll() is not None:
                    log.seek(0)
                    pytest.fail("mosdns exited before listening:\n" + log.read())
                try:
                    with socket.create_connection(("127.0.0.1", port), timeout=0.2):
                        break
                except OSError:
                    if time.monotonic() >= deadline:
                        log.seek(0)
                        pytest.fail("mosdns failed to listen:\n" + log.read())
                    time.sleep(0.05)
            yield port
        finally:
            if process.poll() is None:
                process.send_signal(signal.CTRL_BREAK_EVENT if os.name == "nt" else signal.SIGTERM)
            try:
                process.wait(timeout=10)
            except subprocess.TimeoutExpired:
                process.kill()
                process.wait(timeout=5)
                pytest.fail("mosdns did not shut down after its termination signal")
            # CTRL_BREAK reaches both the Windows shim launcher and Go child.
            # The launcher can report STATUS_CONTROL_C_EXIT while mosdns handles
            # the interrupt normally; assert the child's completed shutdown too.
            expected = (0, 0xC000013A) if os.name == "nt" else (0,)
            deadline = time.monotonic() + 5
            while True:
                log.seek(0)
                shutdown_log = log.read()
                if "all plugins were closed" in shutdown_log:
                    break
                assert time.monotonic() < deadline, shutdown_log
                time.sleep(0.05)
            assert process.returncode in expected, shutdown_log
            with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as probe:
                probe.bind(("127.0.0.1", port))
            with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as probe:
                probe.settimeout(0.2)
                assert probe.connect_ex(("127.0.0.1", port)) != 0, "TCP listener survived shutdown"
            assert config.read_text(encoding="utf-8") == original


def _recv_exact(connection, size):
    data = bytearray()
    while len(data) < size:
        chunk = connection.recv(size - len(data))
        assert chunk, "DNS TCP response ended early"
        data.extend(chunk)
    return bytes(data)


def _skip_name(data, offset):
    while data[offset]:
        if data[offset] & 0xC0 == 0xC0:
            return offset + 2
        offset += data[offset] + 1
    return offset + 1


@pytest.mark.verify
@pytest.mark.parametrize("transport", ["udp", "tcp"])
def test_offline_dns_answer(dns_server, transport):
    question = b"\x07offline\x07example\x04test\x00" + struct.pack("!HH", 1, 1)
    query = struct.pack("!6H", 0x4D44, 0x0100, 1, 0, 0, 0) + question
    address = ("127.0.0.1", dns_server)
    if transport == "udp":
        with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as connection:
            connection.settimeout(3)
            connection.connect(address)
            connection.send(query)
            response = connection.recv(4096)
    else:
        with socket.create_connection(address, timeout=3) as connection:
            connection.sendall(struct.pack("!H", len(query)) + query)
            size, = struct.unpack("!H", _recv_exact(connection, 2))
            response = _recv_exact(connection, size)
    query_id, flags, questions, answers, _, _ = struct.unpack("!6H", response[:12])
    assert query_id == 0x4D44 and flags & 0x8000 and flags & 0xF == 0
    assert questions == 1 and answers == 1
    assert response[12:12 + len(question)] == question
    offset = _skip_name(response, 12) + 4
    offset = _skip_name(response, offset)
    kind, cls, _, length = struct.unpack("!HHIH", response[offset:offset + 10])
    assert (kind, cls, length) == (1, 1, 4)
    assert socket.inet_ntoa(response[offset + 10:offset + 14]) == "192.0.2.42"
