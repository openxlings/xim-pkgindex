"""Official Redis exporter resources, native shim and database-free telemetry."""
import json
import os
from pathlib import Path
import re
import shutil
import socket
import subprocess
import time
from urllib.error import URLError
from urllib.request import urlopen

import pytest

from tests.lib.assertions import (
    assert_no_bashrc_modification, assert_no_direct_path_modification,
    assert_no_direct_pkg_manager, assert_no_exec_xvm, assert_no_typos,
    assert_required_fields, assert_uses_new_api, assert_valid_spec,
    assert_valid_type, assert_valid_xvm_node_kinds,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG_FILE = "pkgs/r/redis-exporter.lua"
VERSION = "1.99.0"


def _runtime_env():
    home = Path(xlings_home()).resolve()
    subos = os.environ.get("XLINGS_TEST_SUBOS") or (
        "current" if (home / "subos/current/bin").is_dir() else "default"
    )
    env = {key: value for key, value in os.environ.items()
           if not key.startswith("XLINGS_")}
    env.update(XLINGS_HOME=str(home), XLINGS_ACTIVE_SUBOS=subos,
               XLINGS_BIN=str(home / "subos" / subos / "bin"),
               XLINGS_SUBOS_LIB=str(home / "subos" / subos / "lib"))
    return env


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
        assert_no_typos(PKG_FILE)
        assert meta.name == "redis-exporter"
        assert meta.programs == ["redis_exporter"]
        assert set(meta.platforms) == {"linux", "macosx", "windows"}
        assert meta.has_installed

    @pytest.mark.static
    def test_official_matrix_and_autoupdate(self):
        lua = shutil.which("lua")
        assert lua, "Lua is required to validate resource declarations"
        result = subprocess.run([lua, "-", str(Path(PKG_FILE).resolve())], input=r'''
import = function() end
dofile(arg[1])
assert(package.spec == "2")
local count = 0
for platform, arches in pairs({linux={"x86_64", "aarch64"},
                              macosx={"x86_64", "aarch64"}, windows={"x86_64"}}) do
    local resources = package.xpm[platform]
    assert(resources.latest.ref == "1.99.0")
    local hashes = resources["1.99.0"].sha256
    for _, arch in ipairs(arches) do
        assert(#hashes[arch] == 64 and hashes[arch]:match("^%x+$"))
        assert(package.extensions.autoupdate.resources.GLOBAL.url[platform][arch])
        count = count + 1
    end
end
assert(count == 5)
assert(package.xpm.windows.archs[1] == "x86_64")
assert(package.xpm.windows["1.99.0"].sha256.aarch64 == nil)
assert(package.extensions.autoupdate.resources.GLOBAL.url.windows.aarch64 == nil)
assert(package.extensions.autoupdate.source == "https://github.com/oliver006/redis_exporter/releases")
''', capture_output=True, text=True, timeout=10)
        assert result.returncode == 0, result.stdout + result.stderr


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
        _xlings("install", under_test("redis-exporter", os.environ.get(
            "XLINGS_TEST_VERSION", VERSION)), "-y")


@pytest.fixture
def exporter_paths():
    home = Path(xlings_home())
    base = home / "subos"
    subos = os.environ.get("XLINGS_TEST_SUBOS") or (
        "current" if (base / "current" / "bin").is_dir() else "default"
    )
    name = "redis_exporter.exe" if os.name == "nt" else "redis_exporter"
    shim = base / subos / "bin" / name
    assert shim.is_file(), f"missing native shim: {shim}"
    namespace = "local" if under_test("redis-exporter").startswith("local:") else "xim"
    payload = home / "data" / "xpkgs" / f"{namespace}-x-redis-exporter" / os.environ.get(
        "XLINGS_TEST_VERSION", VERSION)
    for filename in (name, "LICENSE", "README.md"):
        assert (payload / filename).is_file(), f"missing official payload: {filename}"
    for group_name in ("redis-exporter", "redis-exporter.exe"):
        assert not (base / subos / "bin" / group_name).exists(), "group must not create a broken shim"
    workspace = json.loads((base / subos / ".xlings.json").read_text(encoding="utf-8"))["workspace"]
    assert "redis-exporter" in workspace and "redis_exporter" in workspace
    return shim, payload


class TestVerify:
    @pytest.mark.verify
    def test_version(self, exporter_paths):
        shim, _ = exporter_paths
        result = subprocess.run([str(shim), "--version"], capture_output=True,
                                text=True, timeout=15, check=True, env=_runtime_env())
        assert os.environ.get("XLINGS_TEST_VERSION", VERSION) in result.stdout + result.stderr

    @pytest.mark.verify
    def test_loopback_health_and_metrics_without_redis(self, exporter_paths, tmp_path):
        shim, _ = exporter_paths
        with socket.socket() as sock:
            sock.bind(("127.0.0.1", 0))
            port = sock.getsockname()[1]
        process = None
        log_path = tmp_path / "exporter.log"
        try:
            with log_path.open("w", encoding="utf-8") as log:
                process = subprocess.Popen([
                    str(shim), "--redis.addr=", f"--web.listen-address=127.0.0.1:{port}",
                ], stdout=log, stderr=subprocess.STDOUT, env=_runtime_env())
                deadline = time.monotonic() + 10
                while True:
                    assert process.poll() is None, log_path.read_text(encoding="utf-8")
                    try:
                        with urlopen(f"http://127.0.0.1:{port}/health", timeout=2) as response:
                            assert response.status == 200
                        break
                    except URLError:
                        if time.monotonic() >= deadline:
                            pytest.fail(log_path.read_text(encoding="utf-8"))
                        time.sleep(0.05)
                with urlopen(f"http://127.0.0.1:{port}/metrics", timeout=2) as response:
                    metrics = response.read().decode()
                assert re.search(r'^redis_exporter_build_info\{[^\n]+\} 1$', metrics, re.M)
                assert 'version="v' + os.environ.get("XLINGS_TEST_VERSION", VERSION) + '"' in metrics
                assert re.search(r"^redis_exporter_scrapes_total [1-9][0-9]*$", metrics, re.M)
                assert not re.search(r"^redis_up(?:\{| )", metrics, re.M), "empty address must not scrape Redis"
        finally:
            if process is not None and process.poll() is None:
                process.terminate()
                try:
                    process.wait(timeout=5)
                except subprocess.TimeoutExpired:
                    process.kill()
                    process.wait(timeout=5)
