"""Raw-binary lifecycle and read-only CLI checks in disposable bin configs."""
import json
import os
from pathlib import Path
import re
import shutil
import subprocess

import pytest

from tests.lib.assertions import (
    assert_config_registers_package_name,
    assert_no_bashrc_modification,
    assert_no_direct_path_modification,
    assert_no_direct_pkg_manager,
    assert_no_exec_xvm,
    assert_no_typos,
    assert_required_fields,
    assert_uses_new_api,
    assert_valid_spec,
    assert_valid_type,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

ROOT = Path(__file__).resolve().parents[2]
RECIPE = ROOT / "pkgs/b/bin.lua"
EXE = ".exe" if os.name == "nt" else ""
VERSION = os.environ.get("XLINGS_TEST_VERSION", "0.30.0")


def run_xlings(*args, env=None):
    client = Path(xlings_home()) / "bin" / ("xlings" + EXE)
    command = str(client) if client.is_file() else shutil.which("xlings")
    assert command, "xlings is required"
    result = subprocess.run(
        [command, *args, "--agent"], capture_output=True, text=True,
        encoding="utf-8", errors="replace", timeout=240, env=env,
    )
    output = result.stdout + result.stderr
    assert result.returncode == 0 and "[error]" not in output.lower(), output
    return output


def bin_binary():
    base = Path(xlings_home()) / "subos"
    selected = os.environ.get("XLINGS_TEST_SUBOS")
    for name in ([selected] if selected else ["current", "default"]):
        binary = base / name / "bin" / ("bin" + EXE)
        if binary.is_file():
            return binary
    pytest.fail("Missing bin xvm shim")


def isolated_config(tmp_path, bins=None):
    home = tmp_path / "home"
    home.mkdir()
    config = tmp_path / "config.json"
    config.write_text(json.dumps({"default_path": str(home), "bins": bins or {}}))
    env = dict(os.environ, HOME=str(home), USERPROFILE=str(home),
               XDG_CONFIG_HOME=str(home), APPDATA=str(home), LOCALAPPDATA=str(home),
               BIN_CONFIG=str(config), NO_COLOR="1", CI="")
    return env, config


def run_bin(env, *args):
    result = subprocess.run([str(bin_binary()), *args], env=env, text=True,
                            capture_output=True, check=True, timeout=15)
    return result.stdout + result.stderr


@pytest.mark.static
def test_metadata():
    meta = parse_xpkg(str(RECIPE))
    for check in (assert_required_fields, assert_valid_spec, assert_valid_type,
                  assert_config_registers_package_name):
        check(meta)
    assert_no_typos(str(RECIPE))
    assert meta.spec == "2"
    assert meta.programs == ["bin"]
    assert set(meta.platforms) == {"linux", "macosx", "windows"}


@pytest.mark.static
def test_raw_install_rejects_missing_payload():
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua unavailable; native lifecycle checks cover installation")
    source = r'''
function import() end
assert(loadfile(arg[1]))()
payload = assert(loadfile(arg[2]))()
local root = "/isolated/bin"
local source, files, discard, moved, chmod
pkginfo = {
    name = function() return "bin" end,
    install_dir = function() return root end,
    install_file = function() return source end,
}
fs = { mkdir_p = function(dir) assert(dir == root) end }
os.isfile = function(file) return files[file] == true end
os.mv = function(src, dst)
    assert(src == source and files[src])
    files[src] = nil
    if not discard then files[dst] = true end
    moved = dst
end
system = { exec = function(cmd)
    assert(cmd == 'chmod +x "' .. root .. '/bin"')
    chmod = true
end }
for _, platform in ipairs({"linux", "darwin", "windows"}) do
    for _, arch in ipairs({"amd64", "arm64"}) do
        local windows = platform == "windows"
        local exe = windows and "bin.exe" or "bin"
        source = "/cache/bin_0.30.0_" .. platform .. "_" .. arch .. (windows and ".exe" or "")
        files, discard, moved, chmod = {}, false, nil, false
        assert(not installed())
        local ok, err = pcall(install)
        assert(not ok and tostring(err):find("downloaded binary is missing", 1, true))
        files[source] = true
        assert(install() and installed())
        assert(moved == root .. "/" .. exe and chmod == not windows)
        files[root .. "/" .. exe] = nil
        assert(not installed())
        files[source], discard = true, true
        ok, err = pcall(install)
        assert(not ok and tostring(err):find("files missing", 1, true))
        assert(tostring(err):find(exe, 1, true))
    end
end
'''
    subprocess.run([lua, "-", str(RECIPE), str(ROOT / "libs/payload.lua")],
                   input=source, cwd=ROOT, text=True, capture_output=True,
                   check=True, timeout=20)


@pytest.mark.isolation
def test_subos_compliance():
    for check in (assert_no_bashrc_modification, assert_no_direct_path_modification,
                  assert_no_direct_pkg_manager, assert_no_exec_xvm, assert_uses_new_api):
        check(str(RECIPE))
    source = RECIPE.read_text()
    assert not re.search(r'\b(?:path\.|os\.(?:host|curdir|execv)\(|is_host\(|raise\()', source)


@pytest.mark.index
def test_register_and_search(tmp_path):
    env = dict(os.environ, XLINGS_HOME=str(tmp_path / "xlings"))
    run_xlings("config", "--add-xpkg", str(RECIPE), env=env)
    assert under_test("bin", home=env["XLINGS_HOME"]) in run_xlings("search", "bin", env=env)


@pytest.mark.lifecycle
def test_install():
    run_xlings("config", "--add-xpkg", str(RECIPE))
    local = Path(xlings_home()) / "data/xim-pkgindex-local"
    if (local / "pkgs/b/bin.lua").is_file():
        shutil.copytree(ROOT / "libs", local / "libs", dirs_exist_ok=True)
    run_xlings("install", under_test("bin", VERSION), "--yes")
    assert bin_binary().is_file()
    assert any((Path(xlings_home()) / "data/xpkgs").glob(f"*-x-bin/*/bin{EXE}"))


@pytest.mark.verify
def test_version_help_and_empty_list(tmp_path):
    env, config = isolated_config(tmp_path)
    before = config.read_bytes()
    assert f"bin version {VERSION}" in run_bin(env, "--version")
    assert "Effortless binary manager" in run_bin(env, "--help")
    output = run_bin(env, "list")
    assert output.split() == ["Path", "Version", "URL", "Status"]
    assert config.read_bytes() == before
    # The entry that starts the command keeps its runtime's state there.
    assert {path.name for path in (tmp_path / "home").iterdir()} <= {"openkal", "okrun"}


@pytest.mark.verify
def test_list_reports_missing_pinned_entries_without_installing(tmp_path):
    first, last = str(tmp_path / "a-missing"), str(tmp_path / "z-missing")
    bins = {
        last: {"path": last, "version": "2.0.0", "url": "https://example.invalid/z", "pinned": False},
        first: {"path": first, "version": "1.0.0", "url": "https://example.invalid/a", "pinned": True},
    }
    env, config = isolated_config(tmp_path, bins)
    before = config.read_bytes()
    lines = [line for line in run_bin(env, "list").splitlines() if line.strip()]
    assert lines[1].split() == [first, "*1.0.0", "https://example.invalid/a", "missing", first]
    assert lines[2].split() == [last, "2.0.0", "https://example.invalid/z", "missing", last]
    assert config.read_bytes() == before
    assert not Path(first).exists() and not Path(last).exists()


@pytest.mark.lifecycle
def test_uninstall():
    shim = bin_binary()
    run_xlings("remove", under_test("bin"), "--yes")
    assert not os.path.lexists(shim)
    assert not any((Path(xlings_home()) / "data/xpkgs").glob(f"*-x-bin/*/bin{EXE}"))
