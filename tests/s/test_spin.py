"""Portable Spin CLI registration, payload, and offline lifecycle checks."""
import json
import os
from pathlib import Path
import shutil
import subprocess

import pytest

from tests.lib.assertions import (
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

PKG = "spin"
PKG_FILE = "pkgs/s/spin.lua"
ROOT = Path(__file__).resolve().parents[2]


def run_xlings(*args):
    suffix = ".exe" if os.name == "nt" else ""
    binary = Path(xlings_home()) / "bin" / ("xlings" + suffix)
    command = str(binary) if binary.is_file() else shutil.which("xlings")
    assert command, "xlings is required for lifecycle checks"
    result = subprocess.run([command, *args], capture_output=True, text=True,
                            encoding="utf-8", errors="replace", timeout=180)
    output = result.stdout + result.stderr
    assert result.returncode == 0 and "[error]" not in output.lower(), output
    return output


def shim_path():
    suffix = ".exe" if os.name == "nt" else ""
    base = Path(xlings_home()) / "subos"
    subos = os.environ.get("XLINGS_TEST_SUBOS")
    for name in ([subos] if subos else ["current", "default"]):
        directory = base / name / "bin"
        if directory.is_dir():
            return directory / (PKG + suffix)
    pytest.fail("Missing active subos bin directory")


def assert_offline_cli(tmp_path):
    # Keep Spin's user-managed plugin/template state outside the real home.
    home = tmp_path / "spin-home"
    home.mkdir(exist_ok=True)
    env = {**os.environ, "HOME": str(home), "USERPROFILE": str(home),
           "APPDATA": str(home / "appdata"), "LOCALAPPDATA": str(home / "localappdata"),
           "XDG_CONFIG_HOME": str(home / "config"), "XDG_DATA_HOME": str(home / "data"),
           "XDG_CACHE_HOME": str(home / "cache")}

    def run(*args):
        result = subprocess.run([str(shim_path()), *args], env=env, cwd=tmp_path,
                                capture_output=True, text=True, encoding="utf-8",
                                errors="replace", timeout=30)
        assert result.returncode == 0, result.stdout + result.stderr
        return result.stdout + result.stderr

    assert "spin " + os.environ.get("XLINGS_TEST_VERSION", "4.3.0") in run("--version")
    assert "WebAssembly" in run("templates", "--help")
    assert "No plugins found" in run("plugins", "list", "--installed")
    assert not run("templates", "list").strip()


class TestStatic:
    @pytest.mark.static
    def test_metadata(self):
        meta = parse_xpkg(PKG_FILE)
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_valid_xvm_node_kinds(meta)
        assert_no_typos(PKG_FILE)

    @pytest.mark.static
    def test_installed_requires_complete_payload(self):
        lua = shutil.which("lua5.4") or shutil.which("lua")
        assert lua, "Lua is required for payload checks"
        source = r'''
function import(name)
    if name == "xim.pkgindex.payload" then
        payload = dofile("libs/payload.lua")
    end
end
pkginfo = { install_dir = function() return "/payload" end, name = function() return "spin" end }
local files = {}
os.isfile = function(path) return files[path] == true end
dofile(arg[1])
for _, exe in ipairs({"spin", "spin.exe"}) do
    files = {}
    local required = {exe, "LICENSE", "README.md", "crt.pem", "spin.sig"}
    for _, name in ipairs(required) do files["/payload/" .. name] = true end
    assert(installed(), "complete archive must be recognized")
    for _, name in ipairs(required) do
        files["/payload/" .. name] = nil
        assert(not installed(), "missing " .. name .. " must require repair")
        local ok, err = pcall(payload.require, required)
        assert(not ok and tostring(err):find(name, 1, true), "missing file must be named")
        files["/payload/" .. name] = true
    end
end
'''
        result = subprocess.run([lua, "-", PKG_FILE], input=source, cwd=ROOT,
                                capture_output=True, text=True, timeout=30)
        assert result.returncode == 0, result.stdout + result.stderr


class TestIsolation:
    @pytest.mark.isolation
    def test_isolation(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)


class TestIndex:
    @pytest.mark.index
    def test_register_and_search(self):
        run_xlings("config", "--add-xpkg", str(ROOT / PKG_FILE), "--agent")
        assert PKG in run_xlings("search", under_test(PKG), "--agent")


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install_reinstall_remove(self, tmp_path):
        target = under_test(PKG, os.environ.get("XLINGS_TEST_VERSION", ""))
        run_xlings("install", target, "--yes", "--agent")
        exe = "spin.exe" if os.name == "nt" else "spin"
        payloads = [p for p in (Path(xlings_home()) / "data" / "xpkgs").glob("*-x-spin/*")
                    if (p / exe).is_file()]
        assert payloads, "Install must produce an executable payload"
        for directory in payloads:
            for file in ("LICENSE", "README.md", "crt.pem", "spin.sig"):
                assert (directory / file).is_file(), f"Missing {file}"
        assert_offline_cli(tmp_path)
        run_xlings("install", target, "--yes", "--agent")
        assert_offline_cli(tmp_path)
        assert PKG in run_xlings("list", "--agent")
        shim = shim_path()
        run_xlings("remove", target, "--yes", "--agent")
        assert not shim.exists() and not shim.is_symlink(), "Uninstall must remove the shim"
        assert all(not p.exists() for p in payloads), "Uninstall must remove the payload"
        registry = json.loads((shim.parent.parent / ".xlings.json").read_text(encoding="utf-8"))
        assert not (registry.get("workspace") or {}).get(PKG), "Uninstall must remove the binding"
        # Leave the package installed for the subsequent verify phase and CI cleanup.
        run_xlings("install", target, "--yes", "--agent")


class TestVerify:
    @pytest.mark.verify
    def test_offline_cli(self, tmp_path):
        assert_offline_cli(tmp_path)
