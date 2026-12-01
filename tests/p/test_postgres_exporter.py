"""Portable payload registration and database-free multi-target exporter smoke."""
import json
import os
from pathlib import Path
import shutil
import socket
import subprocess
import time
from urllib.error import HTTPError, URLError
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

PKG_FILE = "pkgs/p/postgres-exporter.lua"
VERSION = "0.21.1"


def _runtime_env():
    # Inherited routing overrides can point outside XLINGS_HOME even when the
    # payload and workspace registry are correctly isolated.
    return {key: value for key, value in os.environ.items()
            if not key.startswith("XLINGS_") or key == "XLINGS_HOME"
            or key.startswith("XLINGS_TEST_")}


def _xlings(*args):
    name = "xlings.exe" if os.name == "nt" else "xlings"
    executable = Path(xlings_home()) / "bin" / name
    if not executable.is_file():
        executable = shutil.which(name)
    assert executable, "native xlings executable missing"
    return subprocess.run([str(executable), *args], capture_output=True,
                          text=True, timeout=180, check=True, env=_runtime_env())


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
        assert meta.spec == "2"
        assert meta.programs == ["postgres_exporter"]
        assert set(meta.platforms) == {"linux", "macosx", "windows"}
        assert meta.has_installed and meta.has_install and meta.has_uninstall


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
        _xlings("install", under_test("postgres-exporter", version), "-y")


@pytest.fixture
def exporter_paths():
    home = Path(xlings_home())
    base = home / "subos"
    subos = os.environ.get("XLINGS_TEST_SUBOS") or (
        "current" if (base / "current" / "bin").is_dir() else "default"
    )
    name = "postgres_exporter.exe" if os.name == "nt" else "postgres_exporter"
    shim = base / subos / "bin" / name
    assert shim.is_file(), f"missing native shim: {shim}"
    namespace = "local" if under_test("postgres-exporter").startswith("local:") else "xim"
    payload = home / "data" / "xpkgs" / f"{namespace}-x-postgres-exporter" / os.environ.get(
        "XLINGS_TEST_VERSION", VERSION)
    for filename in (name, "LICENSE", "NOTICE"):
        assert (payload / filename).is_file(), f"missing official payload: {filename}"
    assert not (base / subos / "bin" / "postgres-exporter").exists(), "group must not create a broken shim"
    workspace = json.loads((base / subos / ".xlings.json").read_text(encoding="utf-8"))["workspace"]
    assert "postgres-exporter" in workspace and "postgres_exporter" in workspace
    return shim, payload


class TestVerify:
    @pytest.mark.verify
    def test_native_version(self, exporter_paths):
        shim, _ = exporter_paths
        result = subprocess.run([str(shim), "--version"], capture_output=True,
                                text=True, timeout=15, check=True, env=_runtime_env())
        assert os.environ.get("XLINGS_TEST_VERSION", VERSION) in result.stdout + result.stderr

    @pytest.mark.verify
    def test_database_free_loopback_metrics(self, exporter_paths, tmp_path):
        shim, _ = exporter_paths
        # Empty datasources are upstream's supported multi-target mode. Remove
        # inherited settings so this smoke never accesses a developer's database.
        env = {key: value for key, value in _runtime_env().items()
               if not key.startswith(("DATA_SOURCE_", "PG_EXPORTER_", "PG"))}
        with socket.socket() as sock:
            sock.bind(("127.0.0.1", 0))
            port = sock.getsockname()[1]
        log_path = tmp_path / "exporter.log"
        process = None
        try:
            with log_path.open("w", encoding="utf-8") as log:
                process = subprocess.Popen([
                    str(shim), "--config.file=",
                    f"--web.listen-address=127.0.0.1:{port}",
                ], cwd=tmp_path, env=env, stdout=log, stderr=subprocess.STDOUT)
                deadline = time.monotonic() + 10
                while True:
                    assert process.poll() is None, log_path.read_text(encoding="utf-8")
                    try:
                        with urlopen(f"http://127.0.0.1:{port}/metrics", timeout=2) as response:
                            assert response.status == 200
                            metrics = response.read().decode()
                        break
                    except HTTPError:
                        raise  # An HTTP error is not a listener-startup delay.
                    except URLError:
                        if time.monotonic() >= deadline:
                            pytest.fail(log_path.read_text(encoding="utf-8"))
                        time.sleep(0.05)
                assert "postgres_exporter_build_info{" in metrics
                assert "go_goroutines " in metrics
                with urlopen(f"http://127.0.0.1:{port}/", timeout=2) as response:
                    assert response.status == 200
                    assert "Postgres Exporter" in response.read().decode()
                # Missing target must fail validation, not attempt a connection.
                with pytest.raises(HTTPError) as error:
                    urlopen(f"http://127.0.0.1:{port}/probe", timeout=2)
                assert error.value.code == 400
        finally:
            if process is not None and process.poll() is None:
                process.terminate()
                try:
                    process.wait(timeout=5)
                except subprocess.TimeoutExpired:
                    process.kill()
                    process.wait(timeout=5)
