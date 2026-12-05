"""Single-node VictoriaMetrics: xvm routing and a loopback metric round trip."""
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
    assert_config_registers_package_name,
    assert_install_succeeds,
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
    assert_xvm_registered,
)
from tests.lib.platform_utils import project_root, under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "victoriametrics"
PKG_FILE = "pkgs/v/victoriametrics.lua"
VERSION = "1.157.0"


def _program():
    subos = Path(xlings_home()) / "subos"
    selected = os.environ.get("XLINGS_TEST_SUBOS", "current")
    bindir = subos / selected / "bin"
    if selected == "current" and not bindir.is_dir():
        bindir = subos / "default" / "bin"
    executable = bindir / (PKG + (".exe" if os.name == "nt" else ""))
    assert executable.is_file(), f"Missing installed shim: {executable}"
    return str(executable)


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    @pytest.mark.parametrize("assertion", [
        assert_required_fields,
        assert_valid_spec,
        assert_valid_type,
        assert_config_registers_package_name,
        assert_valid_xvm_node_kinds,
    ])
    def test_metadata(self, meta, assertion):
        assertion(meta)

    @pytest.mark.static
    def test_no_typos(self):
        assert_no_typos(PKG_FILE)

    @pytest.mark.static
    def test_upstream_executable_aliases(self):
        # Exercise config() for each real upstream filename: Windows filenames
        # encode architecture, unlike the common POSIX executable name.
        script = r'''
import = function() end
assert(loadfile(arg[1]))()
pkginfo = { install_dir = function() return "/payload" end }
for _, exe in ipairs({"victoria-metrics-prod", "victoria-metrics-windows-amd64-prod.exe", "victoria-metrics-windows-arm64-prod.exe"}) do
    os.isfile = function(p) return p == "/payload/" .. exe end
    local registered = false
    xvm = { add = function(name, opt)
        assert(name == "victoriametrics")
        assert(opt.bindir == "/payload")
        assert(opt.alias == exe)
        registered = true
    end }
    assert(installed())
    assert(config())
    assert(registered)
end
os.isfile = function() return false end
assert(not installed())
assert(not pcall(config), "must reject a missing executable")
'''
        result = subprocess.run(
            ["lua", "-", str(Path(project_root()) / PKG_FILE)],
            input=script, capture_output=True, text=True, timeout=10,
        )
        assert result.returncode == 0, result.stdout + result.stderr


class TestIsolation:
    @pytest.mark.isolation
    @pytest.mark.parametrize("assertion", [
        assert_no_exec_xvm,
        assert_no_bashrc_modification,
        assert_no_direct_path_modification,
        assert_uses_new_api,
        assert_no_direct_pkg_manager,
    ])
    def test_isolation(self, assertion):
        assertion(PKG_FILE)


class TestIndex:
    @pytest.mark.index
    def test_registration(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test(PKG, os.environ.get("XLINGS_TEST_VERSION", VERSION)))


class TestVerify:
    @pytest.mark.verify
    def test_version(self):
        result = subprocess.run(
            [_program(), "-version"], capture_output=True, text=True, timeout=20,
        )
        assert result.returncode == 0, result.stdout + result.stderr
        expected = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        assert f"-v{expected}-" in result.stdout + result.stderr

    @pytest.mark.verify
    def test_xvm_registration(self):
        assert_xvm_registered(PKG)

    @pytest.mark.verify
    def test_metric_round_trip(self, tmp_path):
        with socket.socket() as probe:
            probe.bind(("127.0.0.1", 0))
            port = probe.getsockname()[1]
        base = f"http://127.0.0.1:{port}"
        opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
        with (tmp_path / "server.log").open("w+", encoding="utf-8") as log:
            process = subprocess.Popen(
                [_program(), f"-httpListenAddr=127.0.0.1:{port}",
                 f"-storageDataPath={tmp_path / 'data'}",
                 "-memory.allowedBytes=64MiB", "-search.latencyOffset=0s"],
                cwd=tmp_path, stdout=log, stderr=subprocess.STDOUT,
            )
            try:
                deadline = time.monotonic() + 20
                while True:
                    if process.poll() is not None:
                        log.seek(0)
                        pytest.fail(f"VictoriaMetrics exited before becoming ready:\n{log.read()}")
                    try:
                        with opener.open(base + "/health", timeout=1) as response:
                            assert response.status == 200
                        break
                    except urllib.error.URLError:
                        if time.monotonic() >= deadline:
                            log.seek(0)
                            pytest.fail(f"VictoriaMetrics did not become ready:\n{log.read()}")
                        time.sleep(0.1)
                now = int(time.time())
                metric = f'xpkg_metric{{source="xlings"}} 42 {now * 1000}\n'.encode()
                request = urllib.request.Request(base + "/api/v1/import/prometheus", data=metric)
                with opener.open(request, timeout=3) as response:
                    assert response.status == 204
                query = base + f"/api/v1/query?query=xpkg_metric&time={now + 1}&nocache=1"
                while True:
                    with opener.open(query, timeout=3) as response:
                        result = json.load(response)
                    assert result["status"] == "success", result
                    samples = result["data"]["result"]
                    if samples:
                        assert len(samples) == 1, result
                        assert samples[0]["metric"]["source"] == "xlings", result
                        assert samples[0]["value"][1] == "42", result
                        break
                    assert time.monotonic() < deadline, result
                    time.sleep(0.1)
            finally:
                process.terminate()
                try:
                    process.wait(timeout=10)
                except subprocess.TimeoutExpired:
                    process.kill()
                    process.wait(timeout=5)
