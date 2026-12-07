"""Install sish and exercise its SSH/HTTP listeners on loopback only."""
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

PKG_FILE = "pkgs/s/sish.lua"
VERSION = "4.1.2"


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
        "xim.libxpkg.pkginfo", "xim.libxpkg.xvm", "xim.pkgindex.payload",
    }
    assert not re.search(r"\b(?:path\.|is_host\(|os\.host\(|raise\()", meta.raw_content)


@pytest.mark.index
def test_index_registration():
    assert_xim_add_succeeds(PKG_FILE)


@pytest.fixture(scope="module")
def installed_cli():
    package = under_test("sish", VERSION)
    ok, out = XlingsClient.install(package)
    assert ok, out
    subos = os.environ.get("XLINGS_TEST_SUBOS", "current")
    shim = Path(xlings_home()) / "subos" / subos / "bin" / "sish"
    if os.name == "nt":
        shim = shim.with_suffix(".exe")
    namespace = package.split(":", 1)[0]
    payload = Path(xlings_home()) / "data" / "xpkgs" / f"{namespace}-x-sish" / VERSION
    try:
        assert shim.is_file(), f"Missing SubOS shim: {shim}"
        assert (payload / shim.name).is_file(), f"Missing payload: {payload}"
        assert (payload / "LICENSE").is_file()
        yield shim
    finally:
        ok, out = XlingsClient.remove(package)
        assert ok, out
        assert not shim.exists(), f"Uninstall left a shim: {shim}"
        assert not payload.exists(), f"Uninstall left payload: {payload}"
        assert not XvmClient.is_registered("sish")


@pytest.mark.lifecycle
def test_release_registration(installed_cli):
    info = XvmClient.info("sish")
    assert info is not None
    assert info["version"].split(":")[-1] == VERSION
    result = subprocess.run(
        [str(installed_cli), "--version"], capture_output=True,
        text=True, encoding="utf-8", timeout=10,
    )
    assert result.returncode == 0, result.stderr
    assert f"Version: {VERSION}" in result.stdout


def _loopback_port():
    with socket.socket() as listener:
        listener.bind(("127.0.0.1", 0))
        return listener.getsockname()[1]


@pytest.mark.verify
def test_loopback_ssh_and_http(installed_cli, tmp_path):
    # Never read the user's SSH keys or enable public/privileged listeners.
    keys = tmp_path / "keys"
    pubkeys = tmp_path / "pubkeys"
    keys.mkdir()
    pubkeys.mkdir()
    ssh_port = _loopback_port()
    http_port = _loopback_port()
    args = [
        str(installed_cli),
        "--ssh-address", f"127.0.0.1:{ssh_port}",
        "--http-address", f"127.0.0.1:{http_port}",
        "--tcp-address=127.0.0.1", "--localhost-as-all=false",
        "--domain=localhost", "--redirect-root=false",
        "--private-keys-directory", str(keys),
        "--authentication-keys-directory", str(pubkeys),
        "--private-key-passphrase=",
    ]
    env = {**os.environ, "HOME": str(tmp_path), "USERPROFILE": str(tmp_path),
           "XDG_CONFIG_HOME": str(tmp_path)}
    with (tmp_path / "server.log").open("w+", encoding="utf-8") as log:
        server = subprocess.Popen(args, cwd=tmp_path, env=env, stdout=log, stderr=log)
        try:
            deadline = time.monotonic() + 10
            banner = b""
            while time.monotonic() < deadline:
                if server.poll() is not None:
                    break
                try:
                    with socket.create_connection(("127.0.0.1", ssh_port), timeout=0.2) as conn:
                        conn.settimeout(1)
                        banner = conn.recv(128)
                    break
                except OSError:
                    time.sleep(0.05)
            log.flush()
            log.seek(0)
            assert banner.startswith(b"SSH-2.0-sish"), log.read()
            # Bypass any developer/runner HTTP proxy, and do not follow redirects.
            opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
            with pytest.raises(urllib.error.HTTPError) as response:
                opener.open(f"http://127.0.0.1:{http_port}/", timeout=3)
            assert response.value.code == 404
            response.value.close()
            assert (keys / "ssh_key").is_file()
            assert server.poll() is None
        finally:
            if server.poll() is None:
                server.terminate()
            try:
                server.wait(timeout=5)
            except subprocess.TimeoutExpired:
                server.kill()
                server.wait(timeout=5)
