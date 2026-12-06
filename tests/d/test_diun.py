"""Diun CLI packaging and offline argument handling (no daemon or Docker)."""
import os
from pathlib import Path
import re
import shutil
import subprocess

import pytest

from tests.lib.assertions import (
    assert_config_registers_package_name,
    assert_install_succeeds,
    assert_no_bashrc_modification,
    assert_no_direct_path_modification,
    assert_no_direct_pkg_manager,
    assert_no_exec_xvm,
    assert_no_typos,
    assert_platform_supported,
    assert_required_fields,
    assert_uses_new_api,
    assert_valid_spec,
    assert_valid_type,
    assert_valid_xvm_node_kinds,
    assert_xim_add_succeeds,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "diun"
PKG_FILE = "pkgs/d/diun.lua"
ROOT = Path(__file__).resolve().parents[2]


class TestStatic:
    @pytest.mark.static
    def test_metadata(self):
        meta = parse_xpkg(PKG_FILE)
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert meta.spec == "2"
        assert meta.programs == [PKG]
        for platform in ("linux", "macosx", "windows"):
            assert_platform_supported(meta, platform)
        assert_no_typos(PKG_FILE)
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)

    @pytest.mark.static
    def test_missing_payload_is_not_installed(self):
        lua = shutil.which("lua5.4") or shutil.which("lua")
        if not lua:
            pytest.skip("Lua interpreter unavailable")
        subprocess.run(
            [lua, "-"], cwd=ROOT, text=True, capture_output=True, check=True,
            input=r'''
function import() end
local platform = "linux"
pkginfo = {
    install_dir = function() return "/payload" end,
    name = function() return "diun" end,
    platform = function() return platform end,
}
local files = {}
fs = { is_file = function(p) return files[p] == true end }
payload = dofile("libs/payload.lua")
dofile("pkgs/d/diun.lua")
for _, host in ipairs({ "linux", "macosx", "windows" }) do
    platform = host
    local exe = host == "windows" and "diun.exe" or "diun"
    local required = { exe, "LICENSE", "README.md", "CHANGELOG.md" }
    files = {}
    assert(not installed())
    for _, rel in ipairs(required) do files["/payload/" .. rel] = true end
    assert(installed())
    for _, rel in ipairs(required) do
        files["/payload/" .. rel] = nil
        assert(not installed(), "missing payload accepted: " .. rel)
        local ok, err = pcall(payload.require, required)
        assert(not ok and err:find(rel, 1, true), "missing file not diagnosed")
        files["/payload/" .. rel] = true
    end
end
''',
        )


class TestIsolation:
    @pytest.mark.isolation
    def test_isolation(self):
        assert_uses_new_api(PKG_FILE)
        assert_no_exec_xvm(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)


class TestIndex:
    @pytest.mark.index
    def test_register(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test(PKG))


def _diun_bin():
    suffix = ".exe" if os.name == "nt" else ""
    subos = os.environ.get("XLINGS_TEST_SUBOS")
    for name in ([subos] if subos else ["current", "default"]):
        candidate = Path(xlings_home()) / "subos" / name / "bin" / (PKG + suffix)
        if candidate.is_file():
            return str(candidate)
    pytest.fail("Diun shim is missing from the isolated subos")


@pytest.fixture
def diun_env(tmp_path):
    home = tmp_path / "home"
    home.mkdir()
    env = dict(os.environ, HOME=str(home), USERPROFILE=str(home),
               XDG_CONFIG_HOME=str(home / "config"),
               XDG_DATA_HOME=str(home / "data"),
               XDG_CACHE_HOME=str(home / "cache"))
    return env, home


class TestVerify:
    @pytest.mark.verify
    def test_version(self, diun_env):
        env, _ = diun_env
        result = subprocess.run([_diun_bin(), "--version"], env=env, text=True,
                                capture_output=True, check=True, timeout=15)
        assert re.fullmatch(r"v?\d+\.\d+\.\d+\s*", result.stdout), result.stdout

    @pytest.mark.verify
    def test_offline_configuration_help(self, diun_env):
        env, home = diun_env
        result = subprocess.run([_diun_bin(), "serve", "--help"], env=env,
                                text=True, capture_output=True, check=True, timeout=15)
        assert "--config=STRING" in result.stdout
        assert "--grpc-authority" in result.stdout
        assert not list(home.rglob("*")), "Help wrote user state"

    @pytest.mark.verify
    def test_missing_image_rejected_before_connecting(self, diun_env):
        env, home = diun_env
        result = subprocess.run([_diun_bin(), "image", "inspect"], env=env,
                                text=True, capture_output=True, timeout=15)
        assert result.returncode != 0
        assert "missing flags: --image=STRING" in result.stderr
        assert not list(home.rglob("*")), "Argument validation wrote user state"
