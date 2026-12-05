"""Portable shell2http installation and loopback command execution."""
import os
from pathlib import Path
import re
import shlex
import subprocess
import sys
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

PKG_FILE = "pkgs/s/shell2http.lua"
VERSION = "1.18.0"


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
        "xim.libxpkg.xvm", "xim.pkgindex.payload",
    }
    assert not re.search(r"\b(?:path\.|is_host\(|os\.host\(|raise\()", meta.raw_content)


@pytest.mark.index
def test_index_registration():
    assert_xim_add_succeeds(PKG_FILE)


@pytest.fixture(scope="module")
def installed_cli():
    package = under_test("shell2http", VERSION)
    ok, out = XlingsClient.install(package)
    assert ok, out
    subos = os.environ.get("XLINGS_TEST_SUBOS", "current")
    shim = Path(xlings_home()) / "subos" / subos / "bin" / "shell2http"
    if os.name == "nt":
        shim = shim.with_suffix(".exe")
    try:
        assert shim.is_file(), f"Missing installed SubOS shim: {shim}"
        yield shim
    finally:
        ok, out = XlingsClient.remove(package)
        assert ok, out
        assert not shim.exists(), f"Uninstall left a shim: {shim}"
        assert not XvmClient.is_registered("shell2http")


@pytest.mark.lifecycle
def test_release_registration(installed_cli):
    info = XvmClient.info("shell2http")
    assert info is not None
    assert info["version"].split(":")[-1] == VERSION
    result = subprocess.run(
        [str(installed_cli), "-version"], capture_output=True,
        text=True, encoding="utf-8", timeout=10,
    )
    assert result.returncode == 0, result.stderr
    assert VERSION in result.stdout + result.stderr


@pytest.mark.verify
def test_loopback_command_route(installed_cli, tmp_path):
    # -shell= bypasses platform shells; shell2http parses this command with
    # go-shellwords on every OS. Forward slashes preserve Windows path quoting.
    script = tmp_path / "safe command.py"
    script.write_text("print('shell2http route executed')\n", encoding="utf-8")
    command = shlex.join([Path(sys.executable).as_posix(), script.as_posix()])
    log_path = tmp_path / "server.log"
    with log_path.open("w", encoding="utf-8") as log:
        server = subprocess.Popen(
            [str(installed_cli), "-host=127.0.0.1", "-port=0", "-shell=",
             "-no-index", "GET:/run", command],
            cwd=tmp_path, stdout=log, stderr=subprocess.STDOUT,
        )
        try:
            deadline = time.monotonic() + 10
            url = None
            while time.monotonic() < deadline:
                output = log_path.read_text(encoding="utf-8")
                match = re.search(r"listen (http://127\.0\.0\.1:\d+)", output)
                if match:
                    url = match.group(1)
                    break
                assert server.poll() is None, output
                time.sleep(0.05)
            assert url is not None, log_path.read_text(encoding="utf-8")
            # Never send loopback requests through a configured external proxy.
            client = urllib.request.build_opener(urllib.request.ProxyHandler({}))
            with client.open(url + "/run", timeout=5) as response:
                assert response.status == 200
                assert response.read().decode("utf-8").strip() == "shell2http route executed"
            with pytest.raises(urllib.error.HTTPError) as error:
                client.open(url + "/missing", timeout=5)
            assert error.value.code == 404
        finally:
            server.terminate()
            try:
                server.wait(timeout=5)
            except subprocess.TimeoutExpired:
                server.kill()
                server.wait(timeout=5)
