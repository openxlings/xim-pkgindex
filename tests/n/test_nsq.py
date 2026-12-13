"""NSQ's complete CLI distribution, isolated routing, and local messaging."""
import contextlib
import json
import os
from pathlib import Path
import socket
import subprocess
import time
import urllib.error
import urllib.request

import pytest

from tests.lib.assertions import (
    assert_config_registers_package_name,
    assert_install_succeeds,
    assert_no_bashrc_modification,
    assert_no_direct_path_modification,
    assert_no_direct_pkg_manager,
    assert_no_exec_xvm,
    assert_required_fields,
    assert_uses_new_api,
    assert_valid_spec,
    assert_valid_type,
    assert_valid_xvm_node_kinds,
    assert_xim_add_succeeds,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG_FILE = "pkgs/n/nsq.lua"
VERSION = "1.3.0"
PROGRAMS = (
    "nsqd", "nsqlookupd", "nsqadmin", "nsq_stat", "nsq_tail",
    "nsq_to_file", "nsq_to_http", "nsq_to_nsq", "to_nsq",
)


class TestStatic:
    @pytest.mark.static
    def test_metadata(self):
        meta = parse_xpkg(PKG_FILE)
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_valid_xvm_node_kinds(meta)
        assert_config_registers_package_name(meta)
        assert set(meta.programs) == set(PROGRAMS)


class TestIsolation:
    @pytest.mark.isolation
    def test_isolation(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)


class TestIndex:
    @pytest.mark.index
    def test_register(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test("nsq"), timeout=120)


def _bindir():
    root = Path(xlings_home()) / "subos"
    selected = root / os.environ.get("XLINGS_TEST_SUBOS", "current") / "bin"
    return selected if selected.is_dir() else root / "default" / "bin"


def _shim(name):
    path = _bindir() / (name + (".exe" if os.name == "nt" else ""))
    assert path.is_file(), f"Missing NSQ shim: {path}"
    return str(path)


def _run(name, *args, **kwargs):
    result = subprocess.run(
        [_shim(name), *args], capture_output=True, text=True,
        encoding="utf-8", timeout=10, **kwargs,
    )
    assert result.returncode == 0, result.stdout + result.stderr
    return result


@contextlib.contextmanager
def _process(name, args, work):
    # A file avoids deadlocking on an unread daemon log pipe.
    with (work / (name + ".log")).open("w+", encoding="utf-8") as log:
        proc = subprocess.Popen(
            [_shim(name), *args], cwd=work, stdout=log, stderr=log,
        )
        try:
            yield proc
        finally:
            if proc.poll() is None:
                proc.terminate()
                try:
                    proc.wait(timeout=5)
                except subprocess.TimeoutExpired:
                    proc.kill()
                    proc.wait(timeout=5)


def _get(url):
    # Loopback traffic must not go through a developer's configured proxy.
    opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
    with opener.open(url, timeout=0.5) as response:
        return response.read()


def _ready(url, proc):
    deadline = time.monotonic() + 5
    while time.monotonic() < deadline:
        assert proc.poll() is None, f"Server exited before {url} became ready"
        try:
            return _get(url)
        except (OSError, urllib.error.URLError):
            time.sleep(0.05)
    pytest.fail(f"NSQ server did not become ready: {url}")


class TestVerify:
    @pytest.mark.verify
    @pytest.mark.parametrize("program", PROGRAMS)
    def test_programs(self, program):
        if program == "to_nsq":
            # Upstream to_nsq has no version flag; its working producer is
            # exercised by the roundtrip below instead of inventing one.
            assert "nsqd-tcp-address" in _run(program, "--help").stderr
        else:
            expected = os.environ.get("XLINGS_TEST_VERSION", VERSION)
            result = _run(program, "--version")
            assert expected in result.stdout + result.stderr

    @pytest.mark.verify
    def test_group_has_no_phantom_executable(self):
        assert not (_bindir() / "nsq").exists()
        assert not (_bindir() / "nsq.exe").exists()

    @pytest.mark.verify
    def test_complete_payload_and_binding_group(self):
        home = Path(xlings_home())
        registry = json.loads((home / ".xlings.json").read_text(encoding="utf-8"))
        root = registry["versions"]["nsq"]
        assert root["type"] == "group"
        workspace = json.loads(
            (_bindir().parent / ".xlings.json").read_text(encoding="utf-8")
        )["workspace"]
        key = workspace["nsq"]["active"]
        members = root["versions"][key]["bindingMembers"]
        assert set(members) == {"nsq", *PROGRAMS}
        suffix = ".exe" if os.name == "nt" else ""
        for name in PROGRAMS:
            assert workspace[name]["active"] == key
            node = registry["versions"][name]["versions"][key]
            assert (Path(node["path"]) / (name + suffix)).is_file()

    @pytest.mark.verify
    def test_local_messaging(self, tmp_path):
        # Reserve distinct ephemeral ports together before handing them to
        # the servers. No public listeners, host data, or service registration.
        with contextlib.ExitStack() as reservations:
            sockets = [reservations.enter_context(socket.socket()) for _ in range(5)]
            for sock in sockets:
                sock.bind(("127.0.0.1", 0))
            lookup_tcp, lookup_http, nsqd_tcp, nsqd_http, admin_http = (
                sock.getsockname()[1] for sock in sockets
            )
        addr = lambda port: f"127.0.0.1:{port}"
        lookup_url = f"http://{addr(lookup_http)}"
        nsqd_url = f"http://{addr(nsqd_http)}"
        with contextlib.ExitStack() as processes:
            lookup = processes.enter_context(_process("nsqlookupd", [
                "--tcp-address", addr(lookup_tcp), "--http-address", addr(lookup_http),
                "--broadcast-address", "127.0.0.1",
            ], tmp_path))
            _ready(lookup_url + "/ping", lookup)
            broker = processes.enter_context(_process("nsqd", [
                "--tcp-address", addr(nsqd_tcp), "--http-address", addr(nsqd_http),
                "--https-address=", "--broadcast-address", "127.0.0.1",
                "--lookupd-tcp-address", addr(lookup_tcp),
                "--data-path", str(tmp_path),
            ], tmp_path))
            assert _ready(nsqd_url + "/ping", broker) == b"OK"
            admin = processes.enter_context(_process("nsqadmin", [
                "--http-address", addr(admin_http),
                "--lookupd-http-address", addr(lookup_http),
            ], tmp_path))
            assert b"nsqadmin" in _ready(f"http://{addr(admin_http)}/", admin).lower()
            # Create the durable channel before publishing, so a slow consumer
            # cannot lose a message through an ephemeral-channel race.
            opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
            for endpoint in (
                "/topic/create?topic=xpkg",
                "/channel/create?topic=xpkg&channel=acceptance",
            ):
                request = urllib.request.Request(nsqd_url + endpoint, data=b"")
                with opener.open(request, timeout=2) as response:
                    assert response.status == 200
            _run("to_nsq", "--topic", "xpkg", "--nsqd-tcp-address", addr(nsqd_tcp),
                 input="xlings-nsq-roundtrip\n")
            result = _run("nsq_tail", "--topic", "xpkg", "--channel", "acceptance",
                          "--nsqd-tcp-address", addr(nsqd_tcp), "-n", "1")
            assert result.stdout == "xlings-nsq-roundtrip\n"
            stats = json.loads(_get(nsqd_url + "/stats?format=json"))
            topic = next(t for t in stats["topics"] if t["topic_name"] == "xpkg")
            assert topic["message_count"] == 1
            assert topic["channels"][0]["message_count"] == 1
