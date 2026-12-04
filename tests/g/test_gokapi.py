"""Gokapi's isolated server lifecycle and embedded download UI."""
import json
import os
from pathlib import Path
import re
import shutil
import socket
import sqlite3
import subprocess
import time
from urllib.error import URLError
from urllib.request import ProxyHandler, build_opener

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
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "gokapi"
PKG_FILE = "pkgs/g/gokapi.lua"
VERSION = "2.2.4"
ROOT = Path(__file__).resolve().parents[2]


def _xlings(*args):
    suffix = ".exe" if os.name == "nt" else ""
    binary = Path(xlings_home()) / "bin" / ("xlings" + suffix)
    command = str(binary) if binary.is_file() else shutil.which("xlings")
    assert command, "xlings is required"
    result = subprocess.run(
        [command, *args], capture_output=True, text=True,
        encoding="utf-8", errors="replace", timeout=180,
    )
    output = result.stdout + result.stderr
    assert result.returncode == 0 and "[error]" not in output.lower(), output
    return output


def _shim():
    base = Path(xlings_home()) / "subos"
    subos = os.environ.get("XLINGS_TEST_SUBOS", "current")
    bindir = base / subos / "bin"
    if not bindir.is_dir() and subos == "current":
        bindir = base / "default" / "bin"
    shim = bindir / (PKG + (".exe" if os.name == "nt" else ""))
    assert shim.is_file(), f"Missing installed shim: {shim}"
    return shim


@pytest.mark.static
@pytest.mark.parametrize("check", [
    assert_required_fields, assert_valid_spec, assert_valid_type,
    assert_config_registers_package_name, assert_valid_xvm_node_kinds,
])
def test_metadata(check):
    check(parse_xpkg(PKG_FILE))


@pytest.mark.static
def test_spelling():
    assert_no_typos(PKG_FILE)


@pytest.mark.isolation
@pytest.mark.parametrize("check", [
    assert_no_exec_xvm, assert_no_bashrc_modification,
    assert_no_direct_path_modification, assert_uses_new_api,
    assert_no_direct_pkg_manager,
])
def test_isolation(check):
    check(PKG_FILE)


@pytest.mark.isolation
def test_portable_hooks():
    source = (ROOT / PKG_FILE).read_text(encoding="utf-8")
    assert set(re.findall(r'import\("([^"]+)"\)', source)) <= {
        "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.xvm",
        "xim.pkgindex.payload", "xim.pkgindex.shell",
    }
    assert not re.search(r'\b(?:path\.|is_host\(|os\.(?:host|arch|curdir|execv|exists|files)\(|raise\()', source)


@pytest.mark.index
def test_register():
    _xlings("config", "--add-xpkg", str(ROOT / PKG_FILE), "--agent")


@pytest.mark.lifecycle
def test_install():
    _xlings("install", under_test(PKG), "--yes", "--agent")
    _shim()


@pytest.mark.verify
def test_informational_commands_leave_no_state(tmp_path):
    expected = os.environ.get("XLINGS_TEST_VERSION", VERSION)
    for args, text in [(["--version"], expected), (["--help"], "--config-dir")]:
        result = subprocess.run(
            [str(_shim()), *args], cwd=tmp_path, capture_output=True,
            text=True, encoding="utf-8", errors="replace", timeout=15,
        )
        assert result.returncode == 0, result.stdout + result.stderr
        assert text in result.stdout + result.stderr
    assert not list(tmp_path.iterdir())


@pytest.mark.verify
def test_loopback_sqlite_and_download_ui(tmp_path):
    # First-start setup binds all interfaces upstream. Supply a temporary
    # native configuration instead, so this test NEVER exposes that wizard.
    with socket.socket() as sock:
        sock.bind(("127.0.0.1", 0))
        port = sock.getsockname()[1]
    base = f"http://127.0.0.1:{port}/"
    config_dir = tmp_path / "config"
    data_dir = tmp_path / "data"
    config_dir.mkdir()
    data_dir.mkdir()
    database = data_dir / "gokapi.sqlite"
    config = {
        "Authentication": {
            "Method": 0, "Username": "pkgtest",
            "SaltAdmin": "gokapi-isolated-test-admin-salt",
            "SaltFiles": "gokapi-isolated-test-files-salt",
        },
        "Port": f"127.0.0.1:{port}", "ServerUrl": base,
        "RedirectUrl": base + "login", "PublicName": "Gokapi package test",
        "DataDir": data_dir.as_posix(),
        "DatabaseUrl": "sqlite://" + database.as_posix(),
        "ConfigVersion": 22, "MaxFileSizeMB": 5, "MaxMemory": 5,
        "ChunkSize": 5, "MaxParallelUploads": 1,
        "Encryption": {"Level": 0}, "UseSsl": False,
    }
    (config_dir / "config.json").write_text(json.dumps(config), encoding="utf-8")
    env = {key: value for key, value in os.environ.items() if not key.startswith("GOKAPI_")}
    env.update(GOKAPI_CONFIG_DIR=str(config_dir), GOKAPI_DATA_DIR=str(data_dir))
    bootstrap = subprocess.run(
        [str(_shim()), "--deployment-password", "isolated-package-test-password"],
        cwd=tmp_path, env=env, capture_output=True, text=True,
        encoding="utf-8", errors="replace", timeout=15,
    )
    assert bootstrap.returncode == 0, bootstrap.stdout + bootstrap.stderr
    opener = build_opener(ProxyHandler({}))
    with (tmp_path / "server.log").open("w+", encoding="utf-8") as log:
        process = subprocess.Popen(
            [str(_shim())], cwd=tmp_path, env=env,
            stdout=log, stderr=subprocess.STDOUT,
        )
        try:
            deadline = time.monotonic() + 20
            while True:
                assert process.poll() is None, "Gokapi exited before serving HTTP"
                try:
                    with opener.open(base + "login", timeout=1) as response:
                        page = response.read().decode("utf-8")
                        assert response.status == 200
                    break
                except (URLError, TimeoutError):
                    if time.monotonic() >= deadline:
                        pytest.fail("Gokapi did not serve its login page")
                    time.sleep(0.1)
            assert "Gokapi package test" in page
            assert 'type="password"' in page
            # The official single-file release must include its actual WASM
            # download engine, not just an executable that prints a version.
            with opener.open(base + "main.wasm", timeout=5) as response:
                assert response.headers.get_content_type() == "application/wasm"
                assert response.read(8) == b"\x00asm\x01\x00\x00\x00"
            with opener.open(base + "error", timeout=5) as response:
                assert "Gokapi package test" in response.read().decode("utf-8")
            assert database.is_file(), "Server did not initialize its SQLite database"
            with sqlite3.connect(database) as connection:
                assert connection.execute("PRAGMA integrity_check").fetchone() == ("ok",)
        finally:
            if os.name == "nt":
                # Windows xvm shims launch a child instead of exec()ing it.
                # Terminating only the shim leaves the HTTP server running.
                taskkill = Path(os.environ["SystemRoot"]) / "System32" / "taskkill.exe"
                subprocess.run(
                    [str(taskkill), "/PID", str(process.pid), "/T", "/F"],
                    check=True, capture_output=True, timeout=10,
                )
                process.wait(timeout=5)
            else:
                process.terminate()
                try:
                    process.wait(timeout=10)
                except subprocess.TimeoutExpired:
                    process.kill()
                    process.wait(timeout=5)
    with socket.socket() as sock:
        assert sock.connect_ex(("127.0.0.1", port)) != 0, "Server survived cleanup"
