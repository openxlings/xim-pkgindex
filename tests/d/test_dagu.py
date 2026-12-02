"""Portable Dagu CLI: package isolation and read-only schema browsing."""
import json
import os
from pathlib import Path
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
    assert_xvm_registered,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "dagu"
PKG_FILE = "pkgs/d/dagu.lua"
ROOT = Path(__file__).resolve().parents[2]


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_metadata(self, meta):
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
    def test_installed_requires_complete_payload(self):
        lua = shutil.which("lua5.4") or shutil.which("lua")
        if not lua:
            pytest.skip("Lua interpreter unavailable")
        subprocess.run(
            [lua, "-"], cwd=ROOT, text=True, capture_output=True, check=True,
            input=r'''
function import() end
pkginfo = {
    install_dir = function() return "/payload" end,
    name = function() return "dagu" end,
}
payload = dofile("libs/payload.lua")
dofile("pkgs/d/dagu.lua")
local files = {}
os.isfile = function(p) return files[p] == true end
for _, exe in ipairs({ "dagu", "dagu.exe" }) do
    files = {}
    assert(not installed())
    local required = { exe, "LICENSE", "README.md", "README_SCHEMA.md" }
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


@pytest.fixture
def dagu_env(tmp_path):
    home = tmp_path / "home"
    home.mkdir()
    env = dict(os.environ, HOME=str(home), USERPROFILE=str(home),
               XDG_CONFIG_HOME=str(home / "config"),
               XDG_DATA_HOME=str(home / "data"),
               XDG_CACHE_HOME=str(home / "cache"), DAGU_HOME=str(home / "dagu"))
    return env, home


def _dagu_bin():
    suffix = ".exe" if os.name == "nt" else ""
    subos = os.environ.get("XLINGS_TEST_SUBOS")
    for name in ([subos] if subos else ["current", "default"]):
        candidate = Path(xlings_home()) / "subos" / name / "bin" / (PKG + suffix)
        if candidate.is_file():
            return str(candidate)
    pytest.fail("Dagu shim is missing from the isolated subos")


class TestVerify:
    @pytest.mark.verify
    def test_registration(self, monkeypatch):
        if not os.environ.get("XLINGS_TEST_SUBOS"):
            current = Path(xlings_home()) / "subos" / "current" / ".xlings.json"
            monkeypatch.setenv("XLINGS_TEST_SUBOS", "current" if current.is_file() else "default")
        assert_xvm_registered(PKG)

    @pytest.mark.verify
    def test_version_and_help(self, dagu_env):
        env, _ = dagu_env
        # Dagu uses the `version` subcommand, not the unsupported --version flag.
        version = subprocess.run([_dagu_bin(), "version"], env=env, text=True,
                                 capture_output=True, check=True, timeout=15)
        assert version.stdout.strip().split(".")[0].isdigit(), version.stdout
        help_result = subprocess.run([_dagu_bin(), "--help"], env=env, text=True,
                                     capture_output=True, check=True, timeout=15)
        assert "schema" in help_result.stdout
        assert "scheduler" in help_result.stdout

    @pytest.mark.verify
    def test_embedded_schema_without_user_state(self, dagu_env):
        env, home = dagu_env
        result = subprocess.run([_dagu_bin(), "schema", "dag", "steps"], env=env,
                                text=True, capture_output=True, check=True, timeout=15)
        schema = json.loads(result.stdout)
        # Reading the embedded schema exercises real functionality without
        # starting the scheduler, executing workflows, or creating user config.
        variants = schema["oneOf"]
        assert any("items" in variant for variant in variants)
        assert not list(home.rglob("*")), "Read-only schema command wrote user state"
