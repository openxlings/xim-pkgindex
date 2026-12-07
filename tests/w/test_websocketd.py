"""websocketd: isolated installation and an offline WebSocket/child roundtrip."""
import base64
import hashlib
import os
from pathlib import Path
import shutil
import socket
import subprocess
import sys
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

PKG = "websocketd"
VERSION = "0.4.1"
PKG_FILE = "pkgs/w/websocketd.lua"
ROOT = Path(__file__).resolve().parents[2]


@pytest.mark.static
def test_metadata():
    meta = parse_xpkg(PKG_FILE)
    assert_required_fields(meta)
    assert_valid_spec(meta)
    assert_valid_type(meta)
    assert_no_typos(PKG_FILE)
    assert_config_registers_package_name(meta)
    assert_valid_xvm_node_kinds(meta)


@pytest.mark.static
def test_lua_syntax():
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter unavailable")
    subprocess.run([lua, "-e", f"assert(loadfile('{PKG_FILE}'))"],
                   cwd=ROOT, capture_output=True, text=True, check=True, timeout=10)


@pytest.mark.isolation
@pytest.mark.parametrize("check", [
    assert_no_exec_xvm, assert_no_bashrc_modification,
    assert_no_direct_path_modification, assert_no_direct_pkg_manager,
    assert_uses_new_api,
])
def test_isolation(check):
    check(PKG_FILE)


@pytest.mark.index
def test_register():
    assert_xim_add_succeeds(PKG_FILE)


@pytest.mark.lifecycle
def test_install():
    assert_install_succeeds(under_test(PKG), timeout=120)
    roots = list((Path(xlings_home()) / "data" / "xpkgs").glob("*-x-websocketd/*"))
    executable = "websocketd.exe" if os.name == "nt" else "websocketd"
    assert any(all((root / file).is_file() for file in
                   (executable, "LICENSE", "README.md", "CHANGES")) for root in roots)


def _shim():
    subos = Path(xlings_home()) / "subos"
    executable = "websocketd.exe" if os.name == "nt" else "websocketd"
    for scope in (os.environ.get("XLINGS_TEST_SUBOS", "current"), "default"):
        candidate = subos / scope / "bin" / executable
        if candidate.is_file():
            return str(candidate)
    pytest.fail(f"No xvm-routed websocketd shim under {subos}")


@pytest.mark.verify
def test_version():
    result = subprocess.run([_shim(), "--version"], capture_output=True, text=True,
                            check=True, timeout=15)
    assert os.environ.get("XLINGS_TEST_VERSION", VERSION) in result.stdout + result.stderr


def _read_exact(stream, size):
    result = bytearray()
    while len(result) < size:
        chunk = stream.read(size - len(result))
        assert chunk, "WebSocket closed before the response was complete"
        result.extend(chunk)
    return bytes(result)


@pytest.mark.verify
def test_loopback_websocket_child_roundtrip(tmp_path):
    # No shell or third-party WebSocket client: the child is the test Python.
    child = tmp_path / "line child.py"
    child.write_text("import sys\nfor line in sys.stdin:\n print('websocketd:' + line.rstrip('\\n'), flush=True)\n")
    with socket.socket() as reservation:
        reservation.bind(("127.0.0.1", 0))
        port = reservation.getsockname()[1]
    log_path = tmp_path / "websocketd.log"
    with log_path.open("w+") as log:
        proc = subprocess.Popen([
            _shim(), "--address=127.0.0.1", f"--port={port}",
            sys.executable, "-u", str(child),
        ], stdout=log, stderr=subprocess.STDOUT)
        try:
            deadline = time.monotonic() + 15
            while True:
                assert proc.poll() is None, log_path.read_text()
                try:
                    connection = socket.create_connection(("127.0.0.1", port), timeout=1)
                    break
                except ConnectionRefusedError:
                    if time.monotonic() >= deadline:
                        pytest.fail("websocketd did not listen: " + log_path.read_text())
                    time.sleep(0.05)
            with connection:
                connection.settimeout(5)
                key = base64.b64encode(b"websocketd-test!!").decode("ascii")
                connection.sendall((
                    f"GET / HTTP/1.1\r\nHost: 127.0.0.1:{port}\r\n"
                    "Upgrade: websocket\r\nConnection: Upgrade\r\n"
                    f"Sec-WebSocket-Key: {key}\r\nSec-WebSocket-Version: 13\r\n\r\n"
                ).encode("ascii"))
                with connection.makefile("rb") as stream:
                    status = stream.readline()
                    assert b"101 Switching Protocols" in status, status
                    headers = {}
                    while True:
                        line = stream.readline()
                        if line == b"\r\n":
                            break
                        assert line, "Incomplete WebSocket upgrade"
                        name, value = line.decode("ascii").split(":", 1)
                        headers[name.lower()] = value.strip()
                    expected = base64.b64encode(hashlib.sha1(
                        (key + "258EAFA5-E914-47DA-95CA-C5AB0DC85B11").encode("ascii")
                    ).digest()).decode("ascii")
                    assert headers["sec-websocket-accept"] == expected
                    for message in (b"first message", b"second: exact 0123456789"):
                        mask = b"\x12\x34\x56\x78"
                        masked = bytes(value ^ mask[i % 4] for i, value in enumerate(message))
                        connection.sendall(bytes((0x81, 0x80 | len(message))) + mask + masked)
                        frame = _read_exact(stream, 2)
                        assert frame[0] == 0x81 and frame[1] < 126, frame
                        assert _read_exact(stream, frame[1]) == b"websocketd:" + message
                    connection.sendall(b"\x88\x80\x12\x34\x56\x78")
        finally:
            if os.name == "nt" and proc.poll() is None:
                # Windows xvm shims spawn the payload rather than exec it.
                # Killing only the shim leaves the real server listening.
                subprocess.run(["taskkill", "/PID", str(proc.pid), "/T", "/F"],
                               capture_output=True, check=True, timeout=10)
            else:
                proc.terminate()
            try:
                proc.wait(timeout=5)
            except subprocess.TimeoutExpired:
                proc.kill()
                proc.wait(timeout=5)
    with socket.socket() as probe:
        probe.settimeout(1)
        assert probe.connect_ex(("127.0.0.1", port)) != 0, "websocketd listener leaked"
