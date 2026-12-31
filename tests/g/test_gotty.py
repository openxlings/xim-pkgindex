"""GoTTY metadata, isolation and loopback HTTP/WebSocket-to-PTY acceptance."""
import base64
import hashlib
import json
import os
from pathlib import Path
import shutil
import signal
import socket
import struct
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.request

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
from tests.lib.platform_utils import under_test
from tests.lib.xlings_client import place_client
from tests.lib.xpkg_parser import parse_xpkg

ROOT = Path(__file__).resolve().parents[2]
RECIPE = ROOT / "pkgs/g/gotty.lua"
VERSION = "1.11.0"
SUPPORTED = pytest.mark.skipif(sys.platform not in ("linux", "darwin"), reason="upstream has no Windows binaries")


class TestStatic:
    @pytest.mark.static
    def test_metadata(self):
        meta = parse_xpkg(str(RECIPE))
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_no_typos(str(RECIPE))
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)

    @pytest.mark.static
    def test_lua_syntax(self):
        lua = shutil.which("lua5.4") or shutil.which("lua")
        assert lua, "Lua is required to validate the recipe"
        subprocess.run([lua, "-e", f"assert(loadfile({json.dumps(str(RECIPE))}))"], check=True, capture_output=True, timeout=5)


class TestIsolation:
    @pytest.mark.isolation
    def test_hooks(self):
        assert_no_exec_xvm(str(RECIPE))
        assert_no_bashrc_modification(str(RECIPE))
        assert_no_direct_path_modification(str(RECIPE))
        assert_no_direct_pkg_manager(str(RECIPE))
        assert_uses_new_api(str(RECIPE))


@pytest.fixture(scope="module")
def isolated_home():
    """Exercise the edited recipe, never a developer's real home or index."""
    xlings = shutil.which("xlings")
    assert xlings, "xlings is required for index/lifecycle/verify tests"
    with tempfile.TemporaryDirectory(prefix="gotty-xlings-") as tmp:
        home = Path(tmp)
        user = home / "user"
        user.mkdir()
        manager = home / "bin" / ("xlings.exe" if os.name == "nt" else "xlings")
        manager.parent.mkdir()
        place_client(manager.parent.parent)
        bindir = home / "subos/default/bin"
        env = {
            **{key: value for key, value in os.environ.items() if not key.startswith("GOTTY_")},
            "XLINGS_HOME": tmp, "XLINGS_ACTIVE_SUBOS": "default",
            "XLINGS_BIN": str(bindir), "XLINGS_SUBOS_LIB": str(bindir.parent / "lib"),
            "XLINGS_SUBOS_LIBS": str(bindir.parent / "lib"),
            "HOME": str(user), "USERPROFILE": str(user),
            "XDG_CONFIG_HOME": str(home / "config"), "XDG_CACHE_HOME": str(home / "cache"),
            "XDG_DATA_HOME": str(home / "data"), "XDG_STATE_HOME": str(home / "state"),
            "BASH_ENV": os.devnull,
        }

        def run(*args):
            result = subprocess.run(
                [str(manager), *args], env=env, cwd=ROOT, text=True,
                capture_output=True, timeout=180,
            )
            output = result.stdout + result.stderr
            assert result.returncode == 0 and "[error]" not in output.lower(), output
            return output

        run("self", "init", "--home", tmp, "--agent")
        run("config", "--mirror", "GLOBAL", "--agent")
        run("update", "--yes", "--agent")
        for index in ("xim-pkgindex", "xim-pkgindex-local"):
            shutil.copytree(ROOT / "libs", home / "data" / index / "libs", dirs_exist_ok=True)
        run("config", "--add-xpkg", str(RECIPE))
        yield home, env, run


@pytest.fixture(scope="module")
def installed(isolated_home):
    home, env, run = isolated_home
    target = under_test("gotty", VERSION, home=str(home))
    namespace = target.split(":", 1)[0]
    payload = home / "data/xpkgs" / f"{namespace}-x-gotty" / VERSION
    shim = home / "subos/default/bin/gotty"
    run("install", target, "--subos", "default", "-y")
    try:
        assert (payload / "gotty").is_file(), "installation must contain the actual binary"
        assert os.access(payload / "gotty", os.X_OK)
        assert shim.is_file(), "configuration must create an xvm-routed shim"
        workspace = json.loads((home / "subos/default/.xlings.json").read_text())["workspace"]
        assert "gotty" in workspace, "configuration must register GoTTY"
        yield shim, env, payload
    finally:
        run("remove", target, "--subos", "default", "-y")
        assert not payload.exists(), "uninstall must remove the owned payload"
        assert not list((home / "subos").glob("*/bin/gotty*")), "uninstall must remove owned shims"
        for config in (home / "subos").glob("*/.xlings.json"):
            workspace = json.loads(config.read_text()).get("workspace") or {}
            assert "gotty" not in workspace, "uninstall must remove the registration"


class TestIndex:
    @pytest.mark.index
    def test_registration_and_search(self, isolated_home):
        _, _, run = isolated_home
        assert "gotty" in run("search", "gotty")


@SUPPORTED
class TestLifecycle:
    @pytest.mark.lifecycle
    def test_payload_and_registration(self, installed):
        shim, _, payload = installed
        assert shim.is_file() and (payload / "gotty").is_file()


def _send_text(connection, data):
    """Small RFC6455 client frames, without an optional websocket dependency."""
    assert len(data) < 126
    mask = os.urandom(4)
    connection.sendall(bytes((0x81, 0x80 | len(data))) + mask + bytes(byte ^ mask[i % 4] for i, byte in enumerate(data)))


def _read_exact(stream, size):
    data = stream.read(size)
    assert len(data) == size, "GoTTY closed the WebSocket before terminal output completed"
    return data


def _receive_text(stream):
    first, second = _read_exact(stream, 2)
    assert first & 0x80 and first & 0x0F == 1, "expected a complete text frame"
    assert not second & 0x80, "server frames must not be masked"
    size = second & 0x7F
    if size == 126:
        size = struct.unpack("!H", _read_exact(stream, 2))[0]
    elif size == 127:
        size = struct.unpack("!Q", _read_exact(stream, 8))[0]
    return _read_exact(stream, size)


@SUPPORTED
class TestVerify:
    @pytest.mark.verify
    def test_version(self, installed):
        shim, env, _ = installed
        result = subprocess.run([str(shim), "--version"], env=env, capture_output=True, text=True, check=True, timeout=10)
        assert result.stdout.strip() == f"gotty version v{VERSION}"

    @pytest.mark.verify
    def test_loopback_http_and_interactive_pty(self, installed, tmp_path):
        shim, env, _ = installed
        child = tmp_path / "child.py"
        child.write_text(
            "import os, signal, sys, time\n"
            "signal.alarm(8)\n"
            "print('PTY=' + str(sys.stdin.isatty() and sys.stdout.isatty()), flush=True)\n"
            "line = sys.stdin.readline().strip()\n"
            "print('RESULT=' + line[::-1], flush=True)\n"
            "time.sleep(0.5)\n",
            encoding="utf-8",
        )
        with socket.socket() as reserved:
            reserved.bind(("127.0.0.1", 0))
            port = reserved.getsockname()[1]
        assert port > 1024
        url = f"http://127.0.0.1:{port}"
        opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
        with tempfile.TemporaryFile(mode="w+") as log:
            process = subprocess.Popen(
                [str(shim), "--config", os.devnull, "--address", "127.0.0.1", "--port", str(port),
                 "--permit-write", "--once", "--timeout", "10", "--ping-interval", "0",
                 sys.executable, str(child)],
                env=env, cwd=tmp_path, stdout=log, stderr=subprocess.STDOUT, start_new_session=True,
            )
            try:
                deadline = time.monotonic() + 10
                while True:
                    try:
                        with opener.open(url, timeout=1) as response:
                            assert response.status == 200
                            assert b"gotty" in response.read().lower(), "embedded terminal UI must be served"
                        break
                    except urllib.error.URLError:
                        assert process.poll() is None, "GoTTY exited before opening its loopback listener"
                        assert time.monotonic() < deadline, "loopback HTTP listener did not become ready"
                        time.sleep(0.05)
                with socket.create_connection(("127.0.0.1", port), timeout=5) as connection:
                    key = base64.b64encode(os.urandom(16)).decode()
                    connection.sendall((
                        f"GET /ws HTTP/1.1\r\nHost: 127.0.0.1:{port}\r\nOrigin: {url}\r\n"
                        "Upgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Version: 13\r\n"
                        f"Sec-WebSocket-Key: {key}\r\nSec-WebSocket-Protocol: webtty\r\n\r\n"
                    ).encode())
                    with connection.makefile("rb") as stream:
                        assert b"101 Switching Protocols" in stream.readline()
                        headers = {}
                        while (line := stream.readline()) != b"\r\n":
                            assert line, "incomplete websocket handshake"
                            name, value = line.decode().split(":", 1)
                            headers[name.lower()] = value.strip()
                        expected = base64.b64encode(hashlib.sha1((key + "258EAFA5-E914-47DA-95CA-C5AB0DC85B11").encode()).digest()).decode()
                        assert headers["sec-websocket-accept"] == expected
                        _send_text(connection, b'{"AuthToken":""}')
                        output = b""
                        while b"PTY=True" not in output:
                            message = _receive_text(stream)
                            if message.startswith(b"1"):
                                output += base64.b64decode(message[1:])
                        _send_text(connection, b"1gotty-isolated\n")
                        while b"RESULT=detalosi-yttog" not in output:
                            message = _receive_text(stream)
                            if message.startswith(b"1"):
                                output += base64.b64decode(message[1:])
                        assert b"PTY=True" in output and b"RESULT=detalosi-yttog" in output
                assert process.wait(timeout=5) == 0
            finally:
                if process.poll() is None:
                    os.killpg(process.pid, signal.SIGTERM)
                    try:
                        process.wait(timeout=2)
                    except subprocess.TimeoutExpired:
                        os.killpg(process.pid, signal.SIGKILL)
                        process.wait(timeout=2)
                log.seek(0)
                print(log.read())
