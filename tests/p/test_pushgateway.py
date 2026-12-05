"""Pushgateway: isolated installation and a short local HTTP smoke test."""
import os
import shutil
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
    assert_xvm_shim_exists,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "pushgateway"
PKG_FILE = "pkgs/p/pushgateway.lua"
VERSION = "1.11.4"


def _program():
    subos = Path(xlings_home()) / "subos"
    selected = os.environ.get("XLINGS_TEST_SUBOS", "current")
    bindir = subos / selected / "bin"
    if selected == "current" and not bindir.is_dir():
        bindir = subos / "default" / "bin"
    executable = bindir / ("pushgateway.exe" if os.name == "nt" else "pushgateway")
    assert executable.is_file(), f"Missing installed shim: {executable}"
    return str(executable)


def _run(*args):
    return subprocess.run(
        [_program(), *args],
        text=True,
        encoding="utf-8",
        capture_output=True,
        timeout=20,
    )


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_required_fields(self, meta):
        assert_required_fields(meta)

    @pytest.mark.static
    def test_valid_spec(self, meta):
        assert_valid_spec(meta)

    @pytest.mark.static
    def test_valid_type(self, meta):
        assert_valid_type(meta)

    @pytest.mark.static
    def test_no_typos(self):
        assert_no_typos(PKG_FILE)

    @pytest.mark.static
    def test_config_registers_package_name(self, meta):
        assert_config_registers_package_name(meta)

    @pytest.mark.static
    def test_valid_xvm_node_kinds(self, meta):
        assert_valid_xvm_node_kinds(meta)

    @pytest.mark.static
    def test_resource_architecture_mapping_and_autoupdate(self):
        lua = r'''
import = function() end
assert(loadfile(arg[1]))()
assert(package.spec == "2")
assert(package.name == "pushgateway")
assert(package.ci == nil, "ci.mirror superseded by explicit CN legs")
for _, p in ipairs({"linux", "macosx", "windows"}) do
    assert(package.xpm[p].source and package.xpm[p].source.CN, "CN leg on " .. p)
end
assert(package.xvm_enable == true)
assert(package.programs and #package.programs == 1 and package.programs[1] == "pushgateway")

local au = assert(package.extensions and package.extensions.autoupdate, "missing extensions.autoupdate")
assert(au.source == "https://github.com/prometheus/pushgateway/releases")
assert(au.resources and au.resources.GLOBAL and au.resources.GLOBAL.required == true)

local expected = {
    linux = {
        x86_64 = { alias = "amd64", suffix = ".linux-amd64.tar.gz" },
        aarch64 = { alias = "arm64", suffix = ".linux-arm64.tar.gz" },
    },
    macosx = {
        x86_64 = { alias = "amd64", suffix = ".darwin-amd64.tar.gz" },
        aarch64 = { alias = "arm64", suffix = ".darwin-arm64.tar.gz" },
    },
    windows = {
        x86_64 = { alias = "amd64", suffix = ".windows-amd64.zip" },
        aarch64 = { alias = "arm64", suffix = ".windows-arm64.zip" },
    },
}
local count = 0
for platform, arches in pairs(expected) do
    local p = assert(package.xpm[platform], "missing platform: " .. platform)
    local version = assert(p.latest and p.latest.ref, "missing latest ref: " .. platform)
    assert(version == "1.11.4")
    local entry = assert(p[version], "missing version entry: " .. platform)
    for arch, info in pairs(arches) do
        assert(entry.arch_alias[arch] == info.alias, platform .. "/" .. arch)
        local sha = assert(entry.sha256[arch], "missing sha256: " .. platform .. "/" .. arch)
        assert(type(sha) == "string" and #sha == 64 and sha:match("^%x+$"), platform .. "/" .. arch)
        local xpm_url = p.source.GLOBAL:gsub("%${version}", version):gsub("%${arch_alias}", info.alias)
        local auto = au.resources.GLOBAL.url[platform][arch]
        assert(auto:find("${tag}", 1, true) and auto:find("${version}", 1, true),
               "autoupdate template must use ${tag} and ${version}: " .. platform .. "/" .. arch)
        local auto_url = auto:gsub("%${tag}", "v" .. version):gsub("%${version}", version)
        assert(auto_url == xpm_url, "installer/updater URLs disagree: " .. platform .. "/" .. arch)
        count = count + 1
    end
    for arch in pairs(entry.sha256) do
        assert(arches[arch], "unexpected arch: " .. platform .. "/" .. arch)
    end
end
assert(count == 6)
'''
        lua_bin = shutil.which("lua5.4") or shutil.which("lua")
        if not lua_bin:
            pytest.skip("Lua interpreter is unavailable")
        result = subprocess.run(
            [lua_bin, "-", PKG_FILE], input=lua, text=True,
            capture_output=True, check=False,
        )
        assert result.returncode == 0, result.stdout + result.stderr


class TestIndex:
    @pytest.mark.index
    def test_xim_add(self):
        assert_xim_add_succeeds(PKG_FILE)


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


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test(PKG), timeout=120)


class TestVerify:
    @pytest.mark.verify
    def test_version(self):
        result = _run("--version")
        assert result.returncode == 0, result.stdout + result.stderr
        output = result.stdout + result.stderr
        expected = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        assert f"pushgateway, version {expected}" in output

    @pytest.mark.verify
    def test_help(self):
        result = _run("--help")
        assert result.returncode == 0, result.stdout + result.stderr
        assert "The Pushgateway" in result.stdout + result.stderr

    @pytest.mark.verify
    def test_xvm_registered(self):
        assert_xvm_registered(PKG)
        assert_xvm_shim_exists(PKG + (".exe" if os.name == "nt" else ""))

    @pytest.mark.verify
    def test_metrics_endpoint(self, tmp_path):
        with socket.socket() as probe:
            probe.bind(("127.0.0.1", 0))
            port = probe.getsockname()[1]
        url = f"http://127.0.0.1:{port}/metrics"
        opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
        with (tmp_path / "pushgateway.log").open("w+", encoding="utf-8") as log:
            process = subprocess.Popen(
                [_program(), f"--web.listen-address=127.0.0.1:{port}"],
                stdout=log,
                stderr=subprocess.STDOUT,
            )
            try:
                deadline = time.monotonic() + 15
                while True:
                    if process.poll() is not None:
                        log.seek(0)
                        pytest.fail(f"Pushgateway exited before serving metrics:\n{log.read()}")
                    try:
                        with opener.open(url, timeout=1) as response:
                            body = response.read().decode("utf-8")
                        break
                    except (urllib.error.URLError, TimeoutError):
                        if time.monotonic() >= deadline:
                            log.seek(0)
                            pytest.fail(f"Pushgateway did not become ready:\n{log.read()}")
                        time.sleep(0.1)
                assert "pushgateway_build_info" in body
            finally:
                process.terminate()
                try:
                    process.wait(timeout=5)
                except subprocess.TimeoutExpired:
                    process.kill()
                    process.wait(timeout=5)
