"""Official Pyroscope payload and temporary, loopback-only profile round trip."""
import base64
import json
import os
from pathlib import Path
import shutil
import socket
import subprocess
import time
from urllib.error import HTTPError, URLError
from urllib.request import Request, urlopen

import pytest

from tests.lib.assertions import (
    assert_config_registers_package_name, assert_no_bashrc_modification,
    assert_no_direct_path_modification, assert_no_direct_pkg_manager,
    assert_no_exec_xvm, assert_no_typos, assert_required_fields,
    assert_uses_new_api, assert_valid_spec, assert_valid_type,
    assert_valid_xvm_node_kinds,
)
from tests.lib.platform_utils import current_platform, under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG_FILE = "pkgs/p/pyroscope.lua"
VERSION = "2.5.0"
SUPPORTED = pytest.mark.skipif(current_platform() not in ("linux", "macosx"),
                               reason="upstream publishes no Windows Pyroscope binary")


def _runtime_env():
    # A parent subos must not redirect this isolated home's shim or registry.
    return {key: value for key, value in os.environ.items()
            if not key.startswith("XLINGS_") or key == "XLINGS_HOME"
            or key.startswith("XLINGS_TEST_")}


def _xlings(*args):
    executable = Path(xlings_home()) / "bin" / "xlings"
    if not executable.is_file():
        executable = shutil.which("xlings")
    assert executable, "native xlings executable missing"
    result = subprocess.run([str(executable), *args, "--agent"],
                            capture_output=True, text=True, timeout=180,
                            env=_runtime_env())
    assert result.returncode == 0, result.stdout + result.stderr
    return result


@pytest.mark.static
def test_metadata():
    meta = parse_xpkg(PKG_FILE)
    for check in (assert_required_fields, assert_valid_spec, assert_valid_type,
                  assert_valid_xvm_node_kinds, assert_config_registers_package_name):
        check(meta)
    assert_no_typos(PKG_FILE)
    assert meta.name == "pyroscope" and meta.spec == "2"
    assert set(meta.platforms) == {"linux", "macosx"}
    assert meta.programs == ["pyroscope"]
    assert meta.has_installed and meta.has_install and meta.has_uninstall


@pytest.mark.isolation
@pytest.mark.parametrize("check", [
    assert_no_exec_xvm, assert_no_bashrc_modification,
    assert_no_direct_path_modification, assert_no_direct_pkg_manager,
    assert_uses_new_api,
])
def test_subos_isolation(check):
    check(PKG_FILE)


@pytest.mark.index
def test_registration():
    _xlings("config", "--add-xpkg", str(Path(PKG_FILE).resolve()))


@SUPPORTED
@pytest.mark.lifecycle
def test_install():
    version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
    _xlings("install", under_test("pyroscope", version), "--yes")


@pytest.fixture
def pyroscope_paths():
    home = Path(xlings_home())
    base = home / "subos"
    subos = os.environ.get("XLINGS_TEST_SUBOS") or (
        "current" if (base / "current" / "bin").is_dir() else "default"
    )
    shim = base / subos / "bin" / "pyroscope"
    namespace = "local" if under_test("pyroscope").startswith("local:") else "xim"
    payload = home / "data" / "xpkgs" / f"{namespace}-x-pyroscope" / os.environ.get(
        "XLINGS_TEST_VERSION", VERSION)
    assert shim.is_file(), f"missing Pyroscope shim: {shim}"
    for filename in ("pyroscope", "LICENSE", "README.md", "CHANGELOG.md"):
        assert (payload / filename).is_file(), f"missing official payload: {filename}"
    assert not (payload / "profilecli").exists(), "profilecli is a separate upstream archive"
    return shim, payload / "pyroscope"


@SUPPORTED
@pytest.mark.verify
@pytest.mark.parametrize("flag,expected", [
    ("-version", "pyroscope, version"),
    ("-help", "-config.file"),
    ("-modules", "ad-hoc-profiles"),
])
def test_offline_commands(pyroscope_paths, tmp_path, flag, expected):
    env = _runtime_env()
    env.update(HOME=str(tmp_path), XDG_CONFIG_HOME=str(tmp_path / "config"),
               XDG_DATA_HOME=str(tmp_path / "data"))
    for executable in pyroscope_paths:
        result = subprocess.run([str(executable), flag], cwd=tmp_path,
                                capture_output=True, text=True, timeout=15, env=env)
        assert result.returncode == 0, result.stdout + result.stderr
        assert expected in result.stdout + result.stderr
        if flag == "-version":
            assert os.environ.get("XLINGS_TEST_VERSION", VERSION) in result.stdout + result.stderr


@SUPPORTED
@pytest.mark.verify
def test_local_profile_upload_and_retrieval(pyroscope_paths, tmp_path):
    shim, _ = pyroscope_paths
    env = _runtime_env()
    env.update(HOME=str(tmp_path), XDG_CONFIG_HOME=str(tmp_path / "config"),
               XDG_DATA_HOME=str(tmp_path / "data"))
    with socket.socket() as sock:
        sock.bind(("127.0.0.1", 0))
        port = sock.getsockname()[1]
    # Ad hoc mode exercises profile conversion and local object storage without
    # a cluster, cloud credentials, telemetry, self-profiling or embedded Grafana.
    config = tmp_path / "pyroscope.yaml"
    config.write_text(
        "target: ad-hoc-profiles\n"
        "server:\n"
        "  http_listen_address: 127.0.0.1\n"
        f"  http_listen_port: {port}\n"
        "  grpc_listen_address: 127.0.0.1\n"
        "  grpc_listen_port: 0\n"
        "  graceful_shutdown_timeout: 1s\n"
        "storage:\n"
        "  backend: filesystem\n"
        "  filesystem:\n"
        "    dir: ./objects\n"
        "analytics:\n"
        "  reporting_enabled: false\n"
        "tracing:\n"
        "  enabled: false\n"
        "self_profiling:\n"
        "  disable_push: true\n", encoding="utf-8")
    log_path = tmp_path / "pyroscope.log"
    process = None
    service = f"http://127.0.0.1:{port}/adhocprofiles.v1.AdHocProfileService/"

    def request(method, body):
        req = Request(service + method, data=json.dumps(body).encode(), headers={
            "Content-Type": "application/json", "Connect-Protocol-Version": "1",
        })
        with urlopen(req, timeout=3) as response:
            return json.load(response)

    try:
        with log_path.open("w", encoding="utf-8") as log:
            process = subprocess.Popen([str(shim), f"-config.file={config}"],
                                       cwd=tmp_path, env=env, stdout=log,
                                       stderr=subprocess.STDOUT)
            deadline = time.monotonic() + 15
            while True:
                assert process.poll() is None, log_path.read_text(encoding="utf-8")
                try:
                    assert request("List", {}).get("profiles", []) == []
                    break
                except HTTPError:
                    raise
                except URLError:
                    if time.monotonic() >= deadline:
                        pytest.fail(log_path.read_text(encoding="utf-8"))
                    time.sleep(0.05)
            uploaded = request("Upload", {
                "name": "smoke.collapsed",
                "profile": base64.b64encode(b"main;worker 7\nmain;idle 3\n").decode(),
            })
            assert uploaded["name"] == "smoke.collapsed"
            flamegraph = json.loads(uploaded["flamebearerProfile"])
            assert {"worker", "idle"}.issubset(flamegraph["flamebearer"]["names"])
            fetched = request("Get", {"id": uploaded["id"]})
            assert fetched["id"] == uploaded["id"]
            assert fetched["flamebearerProfile"] == uploaded["flamebearerProfile"]
            listed = request("List", {})["profiles"]
            assert any(profile["id"] == uploaded["id"] for profile in listed)
            assert any(path.is_file() for path in (tmp_path / "objects").rglob("*"))
    finally:
        if process is not None and process.poll() is None:
            process.terminate()
            try:
                process.wait(timeout=5)
            except subprocess.TimeoutExpired:
                process.kill()
                process.wait(timeout=5)
    assert process.returncode == 0, log_path.read_text(encoding="utf-8")
