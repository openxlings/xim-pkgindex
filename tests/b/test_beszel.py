"""Official hub payload, native shim and offline loopback health/UI response."""
import json
import os
from pathlib import Path
import shutil
import socket
import subprocess
import time
from urllib.error import URLError
from urllib.request import urlopen

import pytest

from tests.lib.assertions import (
    assert_config_registers_package_name, assert_no_bashrc_modification,
    assert_no_direct_path_modification, assert_no_direct_pkg_manager,
    assert_no_exec_xvm, assert_no_typos, assert_required_fields,
    assert_uses_new_api, assert_valid_spec, assert_valid_type,
    assert_valid_xvm_node_kinds,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG_FILE = "pkgs/b/beszel.lua"
VERSION = "0.21.2"


def _xlings(*args):
    name = "xlings.exe" if os.name == "nt" else "xlings"
    executable = Path(xlings_home()) / "bin" / name
    if not executable.is_file():
        executable = shutil.which(name)
    assert executable, "native xlings executable missing"
    return subprocess.run([str(executable), *args], capture_output=True,
                          text=True, timeout=180, check=True)


class TestStatic:
    @pytest.mark.static
    def test_metadata(self):
        meta = parse_xpkg(PKG_FILE)
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_valid_xvm_node_kinds(meta)
        assert_config_registers_package_name(meta)
        assert_no_typos(PKG_FILE)
        assert meta.programs == ["beszel"]
        assert set(meta.platforms) == {"linux", "macosx", "windows"}
        assert meta.has_installed


class TestIsolation:
    @pytest.mark.isolation
    def test_subos_only(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)


class TestIndex:
    @pytest.mark.index
    def test_registration(self):
        _xlings("config", "--add-xpkg", str(Path(PKG_FILE).resolve()))


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        _xlings("install", under_test("beszel", version), "-y")


@pytest.fixture
def hub_shim():
    home = Path(xlings_home())
    base = home / "subos"
    subos = os.environ.get("XLINGS_TEST_SUBOS") or (
        "current" if (base / "current" / "bin").is_dir() else "default"
    )
    name = "beszel.exe" if os.name == "nt" else "beszel"
    shim = base / subos / "bin" / name
    assert shim.is_file(), f"missing native shim: {shim}"
    namespace = under_test("beszel").split(":", 1)[0]
    payload = home / "data" / "xpkgs" / f"{namespace}-x-beszel" / os.environ.get(
        "XLINGS_TEST_VERSION", VERSION)
    assert (payload / name).is_file(), "installed hub executable missing"
    workspace = json.loads((base / subos / ".xlings.json").read_text(encoding="utf-8"))["workspace"]
    assert "beszel" in workspace
    return shim


class TestVerify:
    @pytest.mark.verify
    def test_hub_health_and_embedded_ui(self, hub_shim, tmp_path):
        # Keep the database, logs and app-specific home out of the user's home.
        env = os.environ.copy()
        for variable in ("HOME", "USERPROFILE", "XDG_CONFIG_HOME", "XDG_DATA_HOME", "XDG_CACHE_HOME"):
            directory = tmp_path / variable.lower()
            directory.mkdir()
            env[variable] = str(directory)
        version = subprocess.run([str(hub_shim), "--version"], cwd=tmp_path,
                                 env=env, capture_output=True, text=True,
                                 timeout=15, check=True)
        assert os.environ.get("XLINGS_TEST_VERSION", VERSION) in version.stdout + version.stderr
        with socket.socket() as sock:
            sock.bind(("127.0.0.1", 0))
            port = sock.getsockname()[1]
        base_url = f"http://127.0.0.1:{port}"
        process = None
        log_file = tmp_path / "hub.log"
        try:
            with log_file.open("w", encoding="utf-8") as log:
                process = subprocess.Popen([
                    str(hub_shim), "serve", f"--http=127.0.0.1:{port}",
                    f"--dir={tmp_path / 'data'}",
                ], cwd=tmp_path, env=env, stdout=log, stderr=subprocess.STDOUT)
                deadline = time.monotonic() + 15
                while True:
                    assert process.poll() is None, log_file.read_text(encoding="utf-8")
                    try:
                        with urlopen(base_url + "/api/health", timeout=2) as response:
                            assert response.status == 200
                            health = json.load(response)
                        break
                    except URLError:
                        if time.monotonic() >= deadline:
                            pytest.fail(log_file.read_text(encoding="utf-8"))
                        time.sleep(0.05)
                assert health["code"] == 200
                subprocess.run([str(hub_shim), "health", "--url", base_url],
                               cwd=tmp_path, env=env, capture_output=True,
                               text=True, timeout=10, check=True)
                with urlopen(base_url, timeout=3) as response:
                    assert response.status == 200
                    assert "text/html" in response.headers["Content-Type"]
                    html = response.read().decode()
                assert "Beszel" in html
                assert "<script" in html
        finally:
            if process is not None and process.poll() is None:
                process.terminate()
                try:
                    process.wait(timeout=5)
                except subprocess.TimeoutExpired:
                    process.kill()
                    process.wait(timeout=5)
