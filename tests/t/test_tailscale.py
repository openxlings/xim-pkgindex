"""Tailscale's standalone tools, without login or system daemon installation."""
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import time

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
)
from tests.lib.platform_utils import skip_if_not, under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "tailscale"
PKG_FILE = "pkgs/t/tailscale.lua"
VERSION = "1.104.7"
ROOT = Path(__file__).resolve().parents[2]


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


def _shim(program):
    subos_root = Path(xlings_home()) / "subos"
    for subos in dict.fromkeys((os.environ.get("XLINGS_TEST_SUBOS", "current"), "default")):
        shim = subos_root / subos / "bin" / program
        if shim.is_file():
            return str(shim)
    pytest.fail(f"Missing installed {program} shim in isolated XLINGS_HOME")


class TestStatic:
    @pytest.mark.static
    def test_metadata(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_no_typos(PKG_FILE)
        assert_valid_xvm_node_kinds(meta)
        assert_config_registers_package_name(meta)
        assert meta.spec == "2"
        assert set(meta.platforms) == {"linux"}
        assert set(meta.programs) == {"tailscale", "tailscaled"}
        assert meta.has_xvm_enable
        assert meta.has_installed and meta.has_install and meta.has_config and meta.has_uninstall

    @pytest.mark.static
    def test_complete_vendor_resource_matrix(self):
        lua = shutil.which("lua5.4") or shutil.which("lua")
        assert lua, "Lua is required to evaluate the resource matrix"
        script = r'''
function import() end
assert(loadfile(arg[1]))()
local xpm = package.xpm
assert(package.ci.mirror == true)
assert(#package.archs == 2)
assert(xpm.source:match("^https://pkgs%.tailscale%.com/stable/"))
local latest = assert(xpm.linux.latest.ref)
local entry = assert(xpm.linux[latest])
for _, arch in ipairs(package.archs) do
    local alias = assert(entry.arch_alias[arch])
    assert(alias == ({ x86_64 = "amd64", aarch64 = "arm64" })[arch])
    local hash = assert(entry.sha256[arch])
    assert(#hash == 64 and hash:match("^[0-9a-f]+$"))
    local url = xpm.source:gsub("%${version}", latest):gsub("%${arch_alias}", alias)
    assert(not url:find("${", 1, true))
    assert(url:match("/tailscale_[%d.]+_" .. alias .. "%.tgz$"))
end
'''
        subprocess.run(
            [lua, "-", str(ROOT / PKG_FILE)], input=script,
            text=True, capture_output=True, check=True, cwd=ROOT,
        )


class TestIsolation:
    @pytest.mark.isolation
    @pytest.mark.parametrize("check", [
        assert_no_exec_xvm,
        assert_no_bashrc_modification,
        assert_no_direct_path_modification,
        assert_uses_new_api,
        assert_no_direct_pkg_manager,
    ])
    def test_isolated_hooks(self, check):
        check(PKG_FILE)


class TestIndex:
    @pytest.mark.index
    def test_register(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    @skip_if_not("linux")
    def test_install(self):
        assert_install_succeeds(under_test(PKG, os.environ.get("XLINGS_TEST_VERSION", VERSION)))


class TestVerify:
    @pytest.mark.verify
    @skip_if_not("linux")
    @pytest.mark.parametrize("program", ["tailscale", "tailscaled"])
    def test_version(self, program):
        expected = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        result = subprocess.run(
            [_shim(program), "--version"], text=True, capture_output=True, timeout=15,
        )
        assert result.returncode == 0, result.stderr
        assert result.stdout.splitlines()[0] == expected

    @pytest.mark.verify
    @skip_if_not("linux")
    def test_private_userspace_daemon_status(self):
        # A short path keeps the Unix socket below its platform length limit.
        # No TUN, root, service, host socket, authentication or external peer is used.
        with tempfile.TemporaryDirectory(prefix="ts-") as temp:
            work = Path(temp)
            socket = work / "daemon.sock"
            env = os.environ.copy()
            for name in ("HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME", "XDG_STATE_HOME", "XDG_DATA_HOME"):
                env[name] = str(work / name.lower())
                Path(env[name]).mkdir()
            env["TS_NO_LOGS_NO_SUPPORT"] = "true"
            with (work / "daemon.log").open("w+") as log:
                daemon = subprocess.Popen(
                    [_shim("tailscaled"), "--tun=userspace-networking", "--state=mem:",
                     f"--statedir={work / 'state'}", f"--socket={socket}",
                     "--no-logs-no-support", "--syspolicy-file="],
                    stdout=log, stderr=subprocess.STDOUT, env=env, cwd=work,
                )
                try:
                    status = None
                    deadline = time.monotonic() + 20
                    while time.monotonic() < deadline and daemon.poll() is None:
                        if socket.exists():
                            result = subprocess.run(
                                [_shim("tailscale"), f"--socket={socket}", "status", "--json"],
                                text=True, capture_output=True, timeout=5, env=env, cwd=work,
                            )
                            if result.returncode == 0:
                                status = json.loads(result.stdout)
                                if status.get("BackendState") == "NeedsLogin":
                                    break
                        time.sleep(0.1)
                    log.flush()
                    log.seek(0)
                    assert status is not None, log.read()
                    assert status["BackendState"] == "NeedsLogin", status
                    assert not status.get("TailscaleIPs"), status
                    assert not status.get("AuthURL"), status
                finally:
                    if daemon.poll() is None:
                        daemon.terminate()
                        try:
                            daemon.wait(timeout=10)
                        except subprocess.TimeoutExpired:
                            daemon.kill()
                            daemon.wait(timeout=5)
