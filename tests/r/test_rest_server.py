"""rest-server: portable installation and an offline restic REST protocol round trip."""
import hashlib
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

PKG_FILE = "pkgs/r/rest-server.lua"
VERSION = "0.15.0"


def native_binary():
    assert os.environ.get("XLINGS_HOME"), "Use an isolated XLINGS_HOME"
    suffix = ".exe" if os.name == "nt" else ""
    for subos in ("current", "default"):
        binary = Path(xlings_home()) / "subos" / subos / "bin" / ("rest-server" + suffix)
        if binary.is_file():
            return binary
    pytest.fail("rest-server's SubOS shim is missing")


class TestStatic:
    @pytest.mark.static
    def test_metadata(self):
        meta = parse_xpkg(PKG_FILE)
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)
        assert_no_typos(PKG_FILE)


class TestIsolation:
    @pytest.mark.isolation
    @pytest.mark.parametrize("check", [
        assert_no_exec_xvm,
        assert_no_bashrc_modification,
        assert_no_direct_path_modification,
        assert_uses_new_api,
        assert_no_direct_pkg_manager,
    ])
    def test_isolation(self, check):
        check(PKG_FILE)


class TestIndex:
    @pytest.mark.index
    def test_register(self):
        assert os.environ.get("XLINGS_HOME"), "Use an isolated XLINGS_HOME"
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert os.environ.get("XLINGS_HOME"), "Use an isolated XLINGS_HOME"
        assert_install_succeeds(under_test("rest-server", VERSION), timeout=120)
        assert native_binary().is_file()


@pytest.fixture
def private_environment(tmp_path):
    env = dict(os.environ)
    # Do not inherit systemd activation or a caller's application configuration.
    for name in tuple(env):
        if name.startswith(("REST_SERVER_", "LISTEN_")):
            del env[name]
    for key, directory in {
        "HOME": "home", "USERPROFILE": "home", "APPDATA": "config",
        "LOCALAPPDATA": "cache", "XDG_CONFIG_HOME": "config",
        "XDG_DATA_HOME": "data", "XDG_CACHE_HOME": "cache",
        "TMPDIR": "temp", "TMP": "temp", "TEMP": "temp",
    }.items():
        target = tmp_path / directory
        target.mkdir(exist_ok=True)
        env[key] = str(target)
    return env


class TestVerify:
    @pytest.mark.verify
    def test_version(self, private_environment, tmp_path):
        result = subprocess.run([str(native_binary()), "--version"],
                                env=private_environment, cwd=tmp_path,
                                capture_output=True, text=True, check=True, timeout=10)
        assert f"rest-server {VERSION}" in result.stdout

    @pytest.mark.verify
    def test_offline_append_only_repository(self, tmp_path, private_environment):
        storage = tmp_path / "storage"
        storage.mkdir()
        # Ask the OS for an unprivileged loopback port; never use the :8000 default.
        with socket.socket() as reservation:
            reservation.bind(("127.0.0.1", 0))
            port = reservation.getsockname()[1]
        base = f"http://127.0.0.1:{port}/offline"
        # Ignore the user's proxy settings even for the loopback HTTP requests.
        client = urllib.request.build_opener(urllib.request.ProxyHandler({}))

        def request(method, path, body=None, status=200):
            req = urllib.request.Request(base + path, data=body, method=method)
            try:
                response = client.open(req, timeout=2)
            except urllib.error.HTTPError as error:
                response = error
            with response:
                data = response.read()
                assert response.code == status, (method, path, response.code, data)
                return data

        log_path = tmp_path / "server.log"
        with log_path.open("wb") as log:
            process = subprocess.Popen([
                str(native_binary()), "--listen", f"127.0.0.1:{port}",
                "--path", str(storage), "--no-auth", "--append-only",
            ], cwd=tmp_path, env=private_environment,
                stdin=subprocess.DEVNULL, stdout=log, stderr=subprocess.STDOUT)
            try:
                deadline = time.monotonic() + 10
                while True:
                    assert process.poll() is None, log_path.read_text(errors="replace")
                    try:
                        request("HEAD", "/config", status=404)
                        break
                    except urllib.error.URLError:
                        assert time.monotonic() < deadline, "rest-server did not become ready"
                        time.sleep(0.05)

                # restic uses POST, not PUT. Repository creation is explicit, and
                # blob names must be the SHA256 of their content (verification stays on).
                request("POST", "/?create=true", b"")
                content = b"isolated restic REST backend round trip\n"
                digest = hashlib.sha256(content).hexdigest()
                path = "/data/" + digest
                request("POST", path, content + b"corrupt", status=400)
                request("POST", path, content)
                assert json.loads(request("GET", "/data/")) == [digest]
                assert request("GET", path) == content
                request("DELETE", path, status=403)
                request("POST", path, b"overwrite", status=403)
                assert request("GET", path) == content
            finally:
                if process.poll() is None:
                    process.terminate()
                try:
                    process.wait(timeout=5)
                except subprocess.TimeoutExpired:
                    process.kill()
                    process.wait(timeout=5)

        assert process.poll() is not None
        stored = storage / "offline" / "data" / digest[:2] / digest
        assert stored.read_bytes() == content
        assert [p for p in storage.rglob("*") if p.is_file()] == [stored]
        # HOME, configuration, caches and OS temporary files are all redirected
        # here and must stay empty: only the chosen repository and log are written.
        for directory in ("home", "config", "data", "cache", "temp"):
            assert not list((tmp_path / directory).rglob("*"))
        assert set(tmp_path.iterdir()) == {
            storage, log_path, *(tmp_path / name for name in
                                  ("home", "config", "data", "cache", "temp")),
        }
