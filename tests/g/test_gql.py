"""GQL resource resolution, real raw-gzip landing, and offline Git queries."""
import gzip
import json
import os
from pathlib import Path
import shutil
import subprocess

import pytest

from tests.lib.assertions import (
    assert_required_fields, assert_valid_spec, assert_valid_type,
    assert_no_typos, assert_valid_xvm_node_kinds,
    assert_config_registers_package_name, assert_no_exec_xvm,
    assert_no_bashrc_modification, assert_no_direct_path_modification,
    assert_uses_new_api, assert_no_direct_pkg_manager, assert_xim_add_succeeds,
    assert_install_succeeds, assert_xvm_registered,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG_FILE = "pkgs/g/gql.lua"
ROOT = Path(__file__).resolve().parents[2]
VERSION = "0.43.0"


def _lua(script, *args):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter is unavailable")
    return subprocess.run([lua, "-", *map(str, args)], input=script, text=True,
                          capture_output=True, cwd=ROOT, check=True).stdout


@pytest.mark.static
def test_metadata_and_five_official_resources():
    meta = parse_xpkg(PKG_FILE)
    for check in (assert_required_fields, assert_valid_spec, assert_valid_type,
                  assert_valid_xvm_node_kinds, assert_config_registers_package_name):
        check(meta)
    assert_no_typos(PKG_FILE)
    assert meta.spec == "2"
    _lua('''
import = function() end
dofile(arg[1])
assert(package.name == "gql" and package.xvm_enable)
assert(#package.programs == 1 and package.programs[1] == "gql")
local expected = {
    linux = {x86_64 = "9dc274bff767f656585909d1ba353a964872ad16ae2a19fda5262da49fa7f34e",
             aarch64 = "53f053f67a530211d9cab87d9a2d48d5fda57e11fbbe424259dd6e6729643ccb"},
    macosx = {x86_64 = "07515473d7c2f61b95c6de41fc21de2a1ebe27324fc457a2aefbdd37eeaa2da4",
              aarch64 = "5f5752c06cce98aca27f3e66803a52b00e1ff99e836b8d812b720e491864c2d4"},
    windows = {x86_64 = "54a6fcfe38233b5ff1efa69fe796e6638da20a70368d4f79337519c0bc699708"},
}
local count = 0
for platform, arches in pairs(expected) do
    local section = assert(package.xpm[platform])
    assert(section.latest.ref == arg[2])
    local suffix = platform == "windows" and "windows.exe"
        or (platform == "macosx" and "macos.gz" or "linux.gz")
    for arch, hash in pairs(arches) do
        assert(section[arg[2]].sha256[arch] == hash)
        local url = section.source:gsub("%${version}", arg[2]):gsub("%${arch}", arch)
        assert(url == "https://github.com/AmrDeveloper/GQL/releases/download/"
            .. arg[2] .. "/gql-" .. arch .. "-" .. suffix)
        count = count + 1
    end
    for arch in pairs(section[arg[2]].sha256) do assert(arches[arch]) end
end
assert(count == 5)
''', PKG_FILE, VERSION)


@pytest.mark.static
@pytest.mark.skipif(os.name == "nt", reason="POSIX Lua harness executes gzip and chmod")
@pytest.mark.parametrize("mode", ["gzip", "preextracted", "windows", "missing"])
def test_real_payload_landing_and_registration(tmp_path, mode):
    cache = tmp_path / "cache with spaces"
    cache.mkdir()
    install = tmp_path / "install with spaces"
    archive = cache / ("gql-x86_64-windows.exe" if mode == "windows" else "gql-x86_64-linux.gz")
    content = b"#!/bin/sh\nprintf 'gql fixture\\n'\n"
    if mode == "gzip":
        with gzip.open(archive, "wb") as stream:
            stream.write(content)
    elif mode == "preextracted":
        archive.with_suffix("").write_bytes(content)
    elif mode == "windows":
        archive.write_bytes(content)
    _lua('''
import = function() end
os.host = function() return "linux" end
shell = dofile("libs/shell.lua")
payload = dofile("libs/payload.lua")
local real_getenv = os.getenv
os.getenv = function(key)
    if key == "OS" then return arg[4] == "windows" and "Windows_NT" or nil end
    return real_getenv(key)
end
os.isfile = function(path)
    local f = io.open(path, "rb")
    if f then f:close(); return true end
    return false
end
os.tryrm = function() end
os.mv = function(src, dst) assert(os.rename(src, dst)) end
os.cp = function(src, dst)
    local input = assert(io.open(src, "rb"))
    local output = assert(io.open(dst, "wb"))
    output:write(input:read("*a")); input:close(); output:close()
end
system = {exec = function(cmd) assert(os.execute(cmd)) end}
fs = {mkdir_p = function(path) shell.exec({"mkdir", "-p", path}) end}
pkginfo = {install_file = function() return arg[2] end,
           install_dir = function() return arg[3] end,
           name = function() return "gql" end}
local added, removed
xvm = {add = function(name, opt) added = {name, opt} end,
       remove = function(name) removed = name end}
dofile(arg[1])
assert(not installed())
if arg[4] == "missing" then
    local ok, err = pcall(install)
    assert(not ok and err:find("executable payload missing", 1, true))
    assert(not installed())
else
    assert(install() and installed())
    assert(config() and added[1] == "gql" and added[2].bindir == arg[3])
    assert(uninstall() and removed == "gql")
    local target = arg[3] .. (arg[4] == "windows" and "/gql.exe" or "/gql")
    assert(os.remove(target))
    assert(not installed())
end
''', PKG_FILE, archive, install, mode)
    assert not (install / "gql").exists()
    assert not (install / "gql.exe").exists()


@pytest.mark.isolation
@pytest.mark.parametrize("check", [assert_no_exec_xvm, assert_no_bashrc_modification,
    assert_no_direct_path_modification, assert_uses_new_api, assert_no_direct_pkg_manager])
def test_isolation(check):
    check(PKG_FILE)


@pytest.mark.index
def test_register():
    assert_xim_add_succeeds(PKG_FILE)


@pytest.mark.lifecycle
def test_install():
    assert_install_succeeds(under_test("gql"))


def _gql(*args):
    bindir = Path(xlings_home()) / "subos" / os.environ.get("XLINGS_TEST_SUBOS", "default") / "bin"
    shim = bindir / ("gql.exe" if os.name == "nt" else "gql")
    assert shim.is_file(), f"Missing GQL shim: {shim}"
    return subprocess.run([str(shim), *map(str, args)], capture_output=True,
                          text=True, encoding="utf-8", timeout=30, check=True).stdout


@pytest.mark.verify
def test_version_help_and_registration():
    assert os.environ.get("XLINGS_TEST_VERSION", VERSION) in _gql("--version")
    assert "--query" in _gql("--help")
    assert_xvm_registered("gql")


@pytest.mark.verify
def test_query_local_git_repository(tmp_path):
    subprocess.run(["git", "init", "-q", str(tmp_path)], check=True, capture_output=True)
    env = dict(os.environ, GIT_AUTHOR_DATE="2026-01-01T00:00:00+00:00",
               GIT_COMMITTER_DATE="2026-01-01T00:00:00+00:00")
    subprocess.run(["git", "-C", str(tmp_path), "-c", "user.name=GQL Fixture",
                    "-c", "user.email=gql@example.invalid", "-c", "commit.gpgsign=false",
                    "commit", "--allow-empty", "-qm", "gql offline fixture"],
                   check=True, capture_output=True, env=env)
    result = _gql("--repos", tmp_path, "--query", "SELECT title FROM commits", "--output", "json")
    assert json.loads(result) == [{"title": "gql offline fixture"}]
