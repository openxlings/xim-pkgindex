"""Sshwifty payload, routing, and offline loopback HTTP interface."""
import json
import os
from pathlib import Path
import re
import socket
import subprocess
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
    assert_xim_add_succeeds,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xlings_client import XlingsClient
from tests.lib.xpkg_parser import parse_xpkg
from tests.lib.xvm_client import XvmClient

PKG_FILE = "pkgs/s/sshwifty.lua"
VERSION = "0.4.13-beta-release"


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


@pytest.mark.static
def test_metadata(meta):
    assert_required_fields(meta)
    assert_valid_spec(meta)
    assert_valid_type(meta)
    assert_no_typos(PKG_FILE)
    assert_config_registers_package_name(meta)
    assert_valid_xvm_node_kinds(meta)


@pytest.mark.isolation
@pytest.mark.parametrize("check", [
    assert_no_exec_xvm,
    assert_no_bashrc_modification,
    assert_no_direct_path_modification,
    assert_no_direct_pkg_manager,
    assert_uses_new_api,
])
def test_isolation(check):
    check(PKG_FILE)


@pytest.mark.isolation
def test_runtime_api_boundary(meta):
    assert set(meta.imports) <= {
        "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.system",
        "xim.libxpkg.xvm", "xim.pkgindex.payload", "xim.pkgindex.winpath",
    }
    assert not re.search(r"\b(?:path\.|is_host\(|os\.host\(|raise\()", meta.raw_content)


@pytest.mark.index
def test_index_registration():
    assert_xim_add_succeeds(PKG_FILE)


@pytest.fixture(scope="module")
def installed_cli():
    package = under_test("sshwifty", VERSION)
    ok, out = XlingsClient.install(package)
    assert ok, out
    subos = os.environ.get("XLINGS_TEST_SUBOS", "current")
    shim = Path(xlings_home()) / "subos" / subos / "bin" / "sshwifty"
    if os.name == "nt":
        shim = shim.with_suffix(".exe")
    namespace = package.split(":", 1)[0]
    root = Path(xlings_home()) / "data" / "xpkgs" / f"{namespace}-x-sshwifty" / VERSION
    try:
        assert shim.is_file(), f"Missing installed SubOS shim: {shim}"
        yield shim, root
    finally:
        ok, out = XlingsClient.remove(package)
        assert ok, out
        assert not shim.exists(), f"Uninstall left a shim: {shim}"
        assert not XvmClient.is_registered("sshwifty")
        assert not root.exists(), f"Uninstall left the payload: {root}"


@pytest.mark.lifecycle
def test_release_registration_and_payload(installed_cli):
    shim, root = installed_cli
    info = XvmClient.info("sshwifty")
    assert info is not None
    assert info["version"].split(":")[-1] == VERSION
    for name in (shim.name, "LICENSE.md", "README.md", "DEPENDENCIES.md", "Note",
                 "sshwifty.conf.example.json", "preset.example.json", "src",
                 "GPG.asc", "SUM.sha512"):
        assert (root / name).is_file(), name
    assert f"Version {VERSION}" in (root / "Note").read_text(encoding="utf-8")
    assert isinstance(json.loads((root / "sshwifty.conf.example.json").read_text()), dict)


@pytest.mark.verify
def test_loopback_web_interface(installed_cli, tmp_path):
    shim, _ = installed_cli
    with socket.socket() as port_socket:
        port_socket.bind(("127.0.0.1", 0))
        port = port_socket.getsockname()[1]
    config = tmp_path / "sshwifty.json"
    config.write_text(json.dumps({
        "HostName": "127.0.0.1", "SharedKey": "", "DialTimeout": 5,
        "Servers": [{
            "ListenInterface": "127.0.0.1", "ListenPort": port,
            "InitialTimeout": 5, "ReadTimeout": 30, "WriteTimeout": 30,
            "HeartbeatTimeout": 15, "ReadDelay": 10, "WriteDelay": 10,
            "AllowedOrigins": f"http://127.0.0.1:{port}",
            "ServerMessage": "isolated package verification",
        }],
        "Presets": [], "OnlyAllowPresetRemotes": True,
    }), encoding="utf-8")
    # Ignore inherited SSHWIFTY_* overrides and never inspect user SSH data.
    env = {k: v for k, v in os.environ.items() if not k.startswith("SSHWIFTY_")}
    env.update(SSHWIFTY_CONFIG=str(config), HOME=str(tmp_path), USERPROFILE=str(tmp_path))
    log_path = tmp_path / "server.log"
    client = urllib.request.build_opener(urllib.request.ProxyHandler({}))
    base = f"http://127.0.0.1:{port}"
    with log_path.open("w", encoding="utf-8") as log:
        server = subprocess.Popen([str(shim)], cwd=tmp_path, env=env,
                                  stdout=log, stderr=subprocess.STDOUT)
        try:
            deadline = time.monotonic() + 10
            while True:
                assert server.poll() is None, log_path.read_text(encoding="utf-8")
                try:
                    with client.open(base + "/", timeout=1) as response:
                        assert response.status == 200
                        assert "text/html" in response.headers["Content-Type"]
                        assert "sshwifty" in response.read().decode("utf-8").lower()
                    break
                except urllib.error.URLError:
                    assert time.monotonic() < deadline, log_path.read_text(encoding="utf-8")
                    time.sleep(0.05)
            request = urllib.request.Request(base + "/sshwifty/socket/verify",
                                             headers={"Origin": base})
            with client.open(request, timeout=5) as response:
                assert response.status == 200
                assert response.headers["X-OnlyAllowPresetRemotes"] == "yes"
                assert response.headers["X-Heartbeat"] == "15"
                data = json.load(response)
                assert data["presets"] == []
                assert "isolated package verification" in data["server_message"]
            with pytest.raises(urllib.error.HTTPError) as missing:
                client.open(base + "/missing-package-test", timeout=5)
            assert missing.value.code == 404
            assert VERSION in log_path.read_text(encoding="utf-8")
        finally:
            server.terminate()
            try:
                server.wait(timeout=5)
            except subprocess.TimeoutExpired:
                server.kill()
                server.wait(timeout=5)
