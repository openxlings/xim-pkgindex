"""Pgweb official binaries: isolated registration and offline command checks."""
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
    assert_valid_xvm_node_kinds,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG_FILE = "pkgs/p/pgweb.lua"
VERSION = "0.17.0"
ROOT = Path(__file__).resolve().parents[2]


def _xlings(*args):
    name = "xlings.exe" if os.name == "nt" else "xlings"
    candidate = Path(xlings_home()) / "bin" / name
    executable = str(candidate) if candidate.is_file() else shutil.which(name)
    assert executable, "native xlings executable missing"
    env = os.environ.copy()
    env["XLINGS_HOME"] = xlings_home()
    subos = os.environ.get("XLINGS_TEST_SUBOS", "default")
    env["XLINGS_BIN"] = str(Path(xlings_home()) / "subos" / subos / "bin")
    env["XLINGS_SUBOS_LIB"] = str(Path(xlings_home()) / "subos" / subos / "lib")
    result = subprocess.run([executable, *args], capture_output=True, text=True,
                            timeout=180, env=env)
    assert result.returncode == 0, result.stdout + result.stderr
    return result


@pytest.mark.static
def test_metadata():
    meta = parse_xpkg(PKG_FILE)
    for check in (assert_required_fields, assert_valid_spec, assert_valid_type,
                  assert_valid_xvm_node_kinds, assert_config_registers_package_name):
        check(meta)
    assert_no_typos(PKG_FILE)
    assert meta.name == "pgweb" and meta.spec == "2"
    assert meta.programs == ["pgweb"]
    assert meta.has_installed and meta.has_install and meta.has_uninstall


@pytest.mark.static
def test_official_matrix_and_autoupdate():
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter unavailable for resource table assertions")
    script = r'''
import = function() end
dofile(arg[1])
assert(package.licenses[1] == "MIT" and package.xvm_enable)
assert(#package.archs == 2)
local auto = package.extensions.autoupdate
assert(auto.source == "https://github.com/sosedoff/pgweb/releases")
assert(not auto.resources.CN)
local count = 0
for platform, osname in pairs({linux="linux", macosx="darwin", windows="windows"}) do
    local section = package.xpm[platform]
    assert(section.latest.ref == "0.17.0")
    local entry = section[section.latest.ref]
    local expected = { x86_64="amd64", aarch64="arm64" }
    if platform == "windows" then
        expected.aarch64 = nil
        assert(not entry.sha256.aarch64)
        assert(not auto.resources.GLOBAL.url.windows.aarch64)
    end
    for arch, alias in pairs(expected) do
        assert(entry.arch_alias[arch] == alias)
        local hash = assert(entry.sha256[arch])
        assert(#hash == 64 and not hash:find("[^0-9a-f]"))
        local base = "https://github.com/sosedoff/pgweb/releases/download/"
        assert(section.source == base .. "v${version}/pgweb_" .. osname .. "_${arch_alias}.zip")
        assert(auto.resources.GLOBAL.url[platform][arch] == base .. "${tag}/pgweb_" .. osname .. "_" .. alias .. ".zip")
        count = count + 1
    end
end
assert(count == 5)
'''
    subprocess.run([lua, "-", str(ROOT / PKG_FILE)], input=script, text=True,
                   capture_output=True, timeout=10, check=True)


@pytest.mark.isolation
@pytest.mark.parametrize("check", [
    assert_no_exec_xvm, assert_no_bashrc_modification,
    assert_no_direct_path_modification, assert_no_direct_pkg_manager,
    assert_uses_new_api,
])
def test_subos_isolation(check):
    check(PKG_FILE)


@pytest.mark.static
@pytest.mark.parametrize("stem,layout", [
    ("pgweb_linux_amd64", "file"),
    ("pgweb_linux_arm64", "file"),
    ("pgweb_darwin_amd64", "file"),
    ("pgweb_darwin_arm64", "file"),
    ("pgweb_linux_amd64", "directory"),
    ("pgweb_windows_amd64", "zip"),
    ("pgweb_windows_amd64", "file"),
])
def test_normalizes_official_executable_names(stem, layout):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter unavailable for hook tests")
    script = r'''
local stem, layout = arg[2], arg[3]
local windows = stem:find("windows", 1, true) ~= nil
local dir, parent = "/install path", "/download path"
local target = dir .. (windows and "/pgweb.exe" or "/pgweb")
local files = {}
if layout == "file" then files[parent .. "/" .. stem] = true end
import = function() end
os.getenv = function(k) if k == "OS" and windows then return "Windows_NT" end end
os.isfile = function(p) return files[p] == true end
os.tryrm = function() end
os.mv = function(src, dst)
    assert(files[src], "missing move source: " .. src)
    files[src], files[dst] = nil, true
end
fs = { mkdir_p = function(p) assert(p == dir) end }
pkginfo = { install_file = function() return parent .. "/" .. stem .. ".zip" end,
            install_dir = function() return dir end }
local function present(list)
    assert(#list == 1 and dir .. "/" .. list[1] == target)
    return files[target] == true
end
payload = {
    unpack = function(opt)
        assert(layout ~= "file" and opt.extracted == stem)
        files[dir .. "/" .. stem] = true
    end,
    present = present,
    require = function(list) assert(present(list), "missing executable"); return true end,
}
local chmod = false
shell = { exec = function(argv)
    assert(not windows and argv[1] == "chmod" and argv[2] == "+x" and argv[3] == target)
    chmod = true
end }
local registered = false
xvm = { add = function(name, opt)
            assert(name == "pgweb" and opt.bindir == dir); registered = true
        end,
        remove = function(name) assert(name == "pgweb"); registered = false end }
dofile(arg[1])
assert(not installed())
assert(install() and installed())
assert(chmod == not windows)
assert(config() and registered)
assert(uninstall() and not registered)
files[target] = nil
assert(not installed())
assert(not pcall(function() payload.require({windows and "pgweb.exe" or "pgweb"}) end))
'''
    subprocess.run([lua, "-", str(ROOT / PKG_FILE), stem, layout], input=script,
                   text=True, capture_output=True, timeout=10, check=True)


@pytest.mark.isolation
def test_supported_hooks_and_shared_payload():
    src = (ROOT / PKG_FILE).read_text()
    assert set(re.findall(r'import\("([^"]+)"\)', src)) == {
        "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.xvm",
        "xim.pkgindex.payload", "xim.pkgindex.shell",
    }
    assert not re.search(r"\b(?:path\.|is_host\(|os\.(?:host|arch|exists|curdir)\(|raise\()", src)
    assert "payload.unpack{ extracted = stem }" in src
    assert "payload.present(required_files())" in src
    assert "payload.require(files)" in src
    assert 'os.mv(dir .. "/" .. stem, dir .. "/" .. files[1])' in src
    assert 'xvm.add("pgweb"' in src and 'xvm.remove("pgweb")' in src


@pytest.mark.index
def test_registration():
    _xlings("config", "--add-xpkg", str(ROOT / PKG_FILE))


@pytest.mark.lifecycle
def test_install():
    _xlings("install", under_test("pgweb", os.environ.get("XLINGS_TEST_VERSION", VERSION)), "-y")


@pytest.fixture
def pgweb_paths():
    home = Path(xlings_home())
    name = "pgweb.exe" if os.name == "nt" else "pgweb"
    base = home / "subos"
    subos = os.environ.get("XLINGS_TEST_SUBOS") or (
        "current" if (base / "current" / "bin").is_dir() else "default"
    )
    shim = base / subos / "bin" / name
    namespace = "local" if under_test("pgweb").startswith("local:") else "xim"
    payload = home / "data" / "xpkgs" / f"{namespace}-x-pgweb" / os.environ.get("XLINGS_TEST_VERSION", VERSION) / name
    assert shim.is_file(), f"missing pgweb shim: {shim}"
    assert payload.is_file(), f"missing normalized pgweb executable: {payload}"
    assert not list(payload.parent.glob("pgweb_*")), "platform-suffixed executable was not normalized"
    return shim, payload


@pytest.mark.verify
@pytest.mark.parametrize("flag,expected,status", [
    ("--version", "Pgweb v", 0),
    ("--help", "Database connection string", 1),
])
def test_offline_commands(pgweb_paths, tmp_path, flag, expected, status):
    # Upstream go-flags reports help as a parse error (exit 1). Both flags exit
    # before opening a browser, listener, or database connection.
    env = os.environ.copy()
    env.update(HOME=str(tmp_path), USERPROFILE=str(tmp_path),
               PGPASSFILE=str(tmp_path / "missing-pgpass"))
    for executable in pgweb_paths:
        result = subprocess.run([str(executable), flag], capture_output=True,
                                text=True, timeout=10, env=env)
        assert result.returncode == status, result.stdout + result.stderr
        output = result.stdout + result.stderr
        assert expected in output
        if flag == "--version":
            assert os.environ.get("XLINGS_TEST_VERSION", VERSION) in output
