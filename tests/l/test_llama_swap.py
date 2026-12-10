"""llama-swap package contracts and model-free local proxy verification."""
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
    assert_required_fields,
    assert_valid_spec,
    assert_valid_type,
    assert_config_registers_package_name,
    assert_valid_xvm_node_kinds,
    assert_no_typos,
    assert_no_exec_xvm,
    assert_no_bashrc_modification,
    assert_no_direct_path_modification,
    assert_uses_new_api,
    assert_no_direct_pkg_manager,
    assert_xim_add_succeeds,
    assert_install_succeeds,
    assert_xvm_registered,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG_FILE = "pkgs/l/llama-swap.lua"
PKG = "llama-swap"


@pytest.mark.static
def test_metadata():
    meta = parse_xpkg(PKG_FILE)
    assert_required_fields(meta)
    assert_valid_spec(meta)
    assert_valid_type(meta)
    assert_config_registers_package_name(meta)
    assert_valid_xvm_node_kinds(meta)
    assert_no_typos(PKG_FILE)


@pytest.mark.isolation
@pytest.mark.parametrize("check", [
    assert_no_exec_xvm,
    assert_no_bashrc_modification,
    assert_no_direct_path_modification,
    assert_uses_new_api,
    assert_no_direct_pkg_manager,
])
def test_isolation(check):
    check(PKG_FILE)


@pytest.mark.index
def test_register():
    assert_xim_add_succeeds(PKG_FILE)


@pytest.mark.lifecycle
def test_install():
    assert_install_succeeds(under_test(PKG))


def _shim():
    base = Path(xlings_home()) / "subos"
    subos = os.environ.get("XLINGS_TEST_SUBOS", "current")
    bindir = base / subos / "bin"
    if not bindir.is_dir():
        bindir = base / "default" / "bin"
    shim = bindir / (PKG + (".exe" if os.name == "nt" else ""))
    assert shim.is_file(), f"Missing installed shim: {shim}"
    return str(shim)


def _run(*args):
    return subprocess.run([_shim(), *args], capture_output=True, text=True,
                          encoding="utf-8", timeout=15)


@pytest.mark.verify
def test_version_and_help():
    result = _run("-version")
    assert result.returncode == 0, result.stdout + result.stderr
    assert "version: v" + os.environ.get("XLINGS_TEST_VERSION", "279") in result.stdout
    result = _run("-help")
    assert result.returncode == 0, result.stdout + result.stderr
    assert "-config" in result.stderr
    assert_xvm_registered(PKG)


@pytest.mark.verify
def test_model_free_proxy_and_embedded_ui(tmp_path):
    conf = tmp_path / "config.yaml"
    conf.write_text("models: {}\nperformance:\n  disabled: true\n", encoding="utf-8")
    result = _run("-validate", "-config", str(conf))
    assert result.returncode == 0, result.stdout + result.stderr
    assert "config is valid: 0 model(s), 0 peer(s)" in result.stdout

    # Isolate optional application configuration; retain XLINGS_HOME for the shim.
    env = dict(os.environ, HOME=str(tmp_path), USERPROFILE=str(tmp_path),
               XDG_CONFIG_HOME=str(tmp_path / "config"),
               XDG_DATA_HOME=str(tmp_path / "data"),
               XLINGS_HOME=xlings_home())
    with socket.socket() as probe:
        probe.bind(("127.0.0.1", 0))
        port = probe.getsockname()[1]
    url = f"http://127.0.0.1:{port}"
    opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
    with (tmp_path / "proxy.log").open("w+", encoding="utf-8") as logs:
        proc = subprocess.Popen([_shim(), "-config", str(conf), "-listen", f"127.0.0.1:{port}"],
                                cwd=tmp_path, env=env, stdout=logs, stderr=subprocess.STDOUT)
        try:
            deadline = time.monotonic() + 15
            while True:
                try:
                    with opener.open(url + "/health", timeout=1) as response:
                        assert response.read().strip() == b"OK"
                    break
                except (urllib.error.URLError, TimeoutError):
                    if proc.poll() is not None or time.monotonic() >= deadline:
                        logs.seek(0)
                        pytest.fail("Proxy did not become healthy:\n" + logs.read())
                    time.sleep(0.05)
            with opener.open(url + "/v1/models", timeout=3) as response:
                assert json.load(response)["data"] == []
            with opener.open(url + "/ui/", timeout=3) as response:
                assert "text/html" in response.headers["Content-Type"]
                assert b"<html" in response.read().lower()
        finally:
            proc.terminate()
            try:
                proc.wait(timeout=5)
            except subprocess.TimeoutExpired:
                proc.kill()
                proc.wait(timeout=5)


@pytest.mark.verify
def test_rejects_invalid_config(tmp_path):
    conf = tmp_path / "invalid.yaml"
    conf.write_text("models: [\n", encoding="utf-8")
    result = _run("-validate", "-config", str(conf))
    assert result.returncode != 0
    assert "config validation failed" in result.stdout
