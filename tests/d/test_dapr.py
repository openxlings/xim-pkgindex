"""Dapr sidecar metadata, isolation and real standalone runtime verification."""
import json
import os
from pathlib import Path
import re
import shutil
import socket
import subprocess
import time
import urllib.error
import urllib.request

import pytest

from tests.lib.assertions import (
    assert_config_registers_package_name, assert_no_bashrc_modification,
    assert_no_direct_path_modification, assert_no_direct_pkg_manager,
    assert_no_exec_xvm, assert_no_typos, assert_required_fields,
    assert_uses_new_api, assert_valid_spec, assert_valid_type,
    assert_valid_xvm_node_kinds,
)
from tests.lib.platform_utils import under_test, xlings_home, xpkgs_dir
from tests.lib.xpkg_parser import parse_xpkg

PKG = "dapr"
PKG_FILE = "pkgs/d/dapr.lua"
VERSION = "1.19.2"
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


def _command_path():
    base = Path(xlings_home()) / "subos"
    subos = os.environ.get("XLINGS_TEST_SUBOS", "current")
    bindir = base / subos / "bin"
    if not bindir.is_dir():
        bindir = base / "default" / "bin"
    exe = bindir / ("daprd.exe" if os.name == "nt" else "daprd")
    assert exe.is_file(), f"Installed daprd xvm shim is missing: {exe}"
    return str(exe)


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_metadata(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_no_typos(PKG_FILE)
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)


class TestIsolation:
    @pytest.mark.isolation
    def test_subos_isolation(self, meta):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        assert not re.search(
            r'\b(?:path\.|is_host\(|os\.(?:host|arch|curdir|exists|execv|files)\(|raise\()',
            meta.raw_content,
        )


class TestIndex:
    @pytest.mark.index
    def test_register(self):
        _xlings("config", "--add-xpkg", str(REPO / PKG_FILE), "--agent")


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        _xlings("install", under_test(PKG), "--yes", "--agent")


class TestVerify:
    @pytest.mark.verify
    def test_payload_and_version(self):
        version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        roots = list(Path(xpkgs_dir()).glob(f"*-x-dapr/{version}"))
        exe = "daprd.exe" if os.name == "nt" else "daprd"
        assert any((root / exe).is_file() for root in roots), roots
        workspace = Path(xlings_home()) / "subos" / os.environ.get("XLINGS_TEST_SUBOS", "default") / ".xlings.json"
        assert workspace.is_file(), f"Installed workspace is missing: {workspace}"
        routes = json.loads(workspace.read_text(encoding="utf-8"))["workspace"]
        assert {"dapr", "daprd"}.issubset(routes), routes
        result = subprocess.run([_command_path(), "--version"], capture_output=True,
                                text=True, check=True, timeout=30)
        assert version in result.stdout + result.stderr

    @pytest.mark.verify
    def test_help(self):
        result = subprocess.run([_command_path(), "--help"], capture_output=True,
                                text=True, check=True, timeout=30)
        output = result.stdout + result.stderr
        assert "--app-id" in output and "--resources-path" in output

    @pytest.mark.verify
    def test_standalone_health_and_metadata(self, tmp_path):
        # Empty resources: no Docker, Kubernetes, cloud, app or state store needed.
        resources = tmp_path / "components"
        resources.mkdir()
        sockets = [socket.socket() for _ in range(4)]
        try:
            for sock in sockets:
                sock.bind(("127.0.0.1", 0))
            http, grpc, internal, metrics = [sock.getsockname()[1] for sock in sockets]
        finally:
            for sock in sockets:
                sock.close()
        app_id = "xim-dapr-smoke"
        command = [
            _command_path(), "--app-id", app_id, "--mode", "standalone",
            "--resources-path", str(resources), "--dapr-http-port", str(http),
            "--dapr-grpc-port", str(grpc), "--dapr-internal-grpc-port", str(internal),
            "--metrics-port", str(metrics), "--dapr-listen-addresses", "127.0.0.1",
            "--placement-host-address", "", "--scheduler-host-address", "",
        ]
        opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
        url = f"http://127.0.0.1:{http}/v1.0"
        with (tmp_path / "daprd.log").open("w+", encoding="utf-8") as log:
            process = subprocess.Popen(command, cwd=tmp_path, stdout=log, stderr=log)
            try:
                deadline = time.monotonic() + 20
                while time.monotonic() < deadline:
                    assert process.poll() is None, "daprd exited before becoming healthy"
                    try:
                        with opener.open(url + "/healthz", timeout=1) as response:
                            if response.status == 204:
                                break
                    except (urllib.error.URLError, TimeoutError):
                        time.sleep(0.1)
                else:
                    log.seek(0)
                    pytest.fail("daprd never became healthy:\n" + log.read())
                with opener.open(url + "/metadata", timeout=3) as response:
                    metadata = json.load(response)
                assert metadata["id"] == app_id
                assert metadata["runtimeVersion"] == os.environ.get("XLINGS_TEST_VERSION", VERSION)
            finally:
                if os.name == "nt" and process.poll() is None:
                    # The Windows xvm shim waits on the actual sidecar process.
                    subprocess.run(
                        ["taskkill", "/PID", str(process.pid), "/T", "/F"],
                        check=True, capture_output=True, timeout=10,
                    )
                elif process.poll() is None:
                    process.terminate()
                try:
                    process.wait(timeout=10)
                except subprocess.TimeoutExpired:
                    process.kill()
                    process.wait(timeout=5)
                with socket.socket() as sock:
                    sock.settimeout(1)
                    assert sock.connect_ex(("127.0.0.1", http)) != 0, "Temporary daprd survived cleanup"
