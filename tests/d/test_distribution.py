"""Tests for the CNCF Distribution OCI registry package."""
import json
import os
from pathlib import Path
import shutil
import socket
import subprocess
import tempfile
import time
import urllib.error
import urllib.request

import pytest

from tests.lib.assertions import (
    assert_install_succeeds,
    assert_no_bashrc_modification,
    assert_no_direct_path_modification,
    assert_no_direct_pkg_manager,
    assert_no_exec_xvm,
    assert_no_typos,
    assert_required_fields,
    assert_uninstall_succeeds,
    assert_uses_new_api,
    assert_valid_spec,
    assert_valid_type,
    assert_valid_xvm_node_kinds,
    assert_xim_add_succeeds,
    assert_xvm_registered,
)
from tests.lib.platform_utils import skip_if_not, under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "distribution"
PKG_FILE = "pkgs/d/distribution.lua"
VERSION = "3.1.2"
REQUIRED_PAYLOAD = {"registry", "LICENSE", "README.md"}
ROOT = Path(__file__).resolve().parents[2]


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


@pytest.mark.static
class TestStatic:
    def test_metadata(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert meta.name == PKG
        assert meta.programs == ["registry"]
        assert meta.platforms == {"linux": True}
        assert_no_typos(PKG_FILE)


@pytest.mark.isolation
class TestIsolation:
    def test_no_exec_xvm(self):
        assert_no_exec_xvm(PKG_FILE)

    def test_no_shell_profile_edits(self):
        assert_no_bashrc_modification(PKG_FILE)

    def test_no_path_edits(self):
        assert_no_direct_path_modification(PKG_FILE)

    def test_new_api(self):
        assert_uses_new_api(PKG_FILE)

    def test_no_host_package_manager(self):
        assert_no_direct_pkg_manager(PKG_FILE)

    def test_valid_xvm_registration(self, meta):
        assert_valid_xvm_node_kinds(meta)


@pytest.mark.index
def test_index_registration():
    assert_xim_add_succeeds(PKG_FILE)


@pytest.fixture(scope="module")
def installed():
    home = Path(xlings_home())
    local_index = home / "data" / "xim-pkgindex-local"
    local_index.mkdir(parents=True, exist_ok=True)
    shutil.copytree(ROOT / "libs", local_index / "libs", dirs_exist_ok=True)
    assert_xim_add_succeeds(PKG_FILE)
    target = under_test(PKG, VERSION)
    assert_install_succeeds(target, timeout=240)
    try:
        candidates = list(
            Path(xlings_home()).glob(f"data/xpkgs/*-x-{PKG}/{VERSION}/registry")
        )
        assert candidates, "installed registry payload executable is missing"
        binary = candidates[0]
        assert all((binary.parent / name).is_file() for name in REQUIRED_PAYLOAD)
        yield binary
    finally:
        assert_uninstall_succeeds(target)
        subos = os.environ.get("XLINGS_TEST_SUBOS", "default")
        state = json.loads(
            (Path(xlings_home()) / "subos" / subos / ".xlings.json").read_text(
                encoding="utf-8"
            )
        )
        assert "registry" not in state.get("workspace", {}), (
            "uninstall left a registry workspace entry"
        )
        assert not list(
            Path(xlings_home()).glob(f"data/xpkgs/*-x-{PKG}/{VERSION}/registry")
        ), "uninstall left the registry payload"



@pytest.mark.lifecycle
@skip_if_not("linux")
def test_install_and_xvm_registration(installed):
    assert os.access(installed, os.X_OK), f"registry is not executable: {installed}"
    assert_xvm_registered("registry")


@pytest.mark.verify
@skip_if_not("linux")
def test_registry_version(installed):
    result = subprocess.run(
        [str(installed), "--version"],
        capture_output=True,
        text=True,
        timeout=15,
    )
    assert result.returncode == 0, result.stderr
    assert VERSION in result.stdout + result.stderr


@pytest.mark.verify
@skip_if_not("linux")
def test_registry_serves_v2_on_loopback(installed):
    with tempfile.TemporaryDirectory(prefix="distribution-registry-") as work:
        workdir = Path(work)
        storage = workdir / "storage"
        storage.mkdir()
        config = workdir / "config.yml"

        with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as sock:
            sock.bind(("127.0.0.1", 0))
            port = sock.getsockname()[1]

        config.write_text(
            "version: 0.1\n"
            "log:\n"
            "  level: error\n"
            "storage:\n"
            "  filesystem:\n"
            f"    rootdirectory: {json.dumps(str(storage))}\n"
            "http:\n"
            f"  addr: 127.0.0.1:{port}\n",
            encoding="utf-8",
        )
        env = {
            "HOME": work,
            "XLINGS_HOME": xlings_home(),
            "PATH": os.environ.get("PATH", ""),
            "TMPDIR": work,
        }
        process = subprocess.Popen(
            [str(installed), "serve", str(config)],
            cwd=work,
            env=env,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            text=True,
        )
        opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
        try:
            deadline = time.monotonic() + 15
            last_error = "registry did not become ready"
            while time.monotonic() < deadline:
                if process.poll() is not None:
                    stdout, stderr = process.communicate()
                    pytest.fail(
                        f"registry exited early ({process.returncode}): {stdout}\n{stderr}"
                    )
                try:
                    with opener.open(f"http://127.0.0.1:{port}/v2/", timeout=1) as response:
                        assert response.status == 200
                        assert json.loads(response.read()) == {}
                        assert response.headers.get("Docker-Distribution-Api-Version") == (
                            "registry/2.0"
                        )
                        return
                except urllib.error.HTTPError as exc:
                    pytest.fail(f"registry /v2/ returned HTTP {exc.code}")
                except (urllib.error.URLError, TimeoutError, OSError) as exc:
                    last_error = str(exc)
                    time.sleep(0.1)
            pytest.fail(f"registry /v2/ did not become ready: {last_error}")
        finally:
            if process.poll() is None:
                process.terminate()
            try:
                process.wait(timeout=5)
            except subprocess.TimeoutExpired:
                process.kill()
                process.wait(timeout=5)
            process.stdout.close()
            process.stderr.close()


@pytest.mark.verify
@skip_if_not("linux")
def test_linux_binary_has_no_dynamic_dependencies(installed):
    program_headers = subprocess.run(
        ["readelf", "-l", str(installed)],
        capture_output=True,
        text=True,
        timeout=10,
    )
    assert program_headers.returncode == 0, program_headers.stderr
    assert "INTERP" not in program_headers.stdout

    dynamic = subprocess.run(
        ["readelf", "-d", str(installed)],
        capture_output=True,
        text=True,
        timeout=10,
    )
    assert dynamic.returncode == 0, dynamic.stderr
    assert "NEEDED" not in dynamic.stdout
