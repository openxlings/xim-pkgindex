"""Pixi archive resolution, payload checks, routing and offline workspace smoke."""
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
    assert_required_fields,
    assert_uses_new_api,
    assert_valid_spec,
    assert_valid_type,
    assert_valid_xvm_node_kinds,
    assert_xim_add_succeeds,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG_FILE = "pkgs/p/pixi.lua"
VERSION = "0.86.0"
ROOT = Path(__file__).resolve().parents[2]


def _lua(script):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter unavailable")
    result = subprocess.run(
        [lua, "-", PKG_FILE], input=script, text=True,
        capture_output=True, cwd=ROOT, timeout=20,
    )
    assert result.returncode == 0, result.stdout + result.stderr


@pytest.mark.static
class TestStatic:
    def test_metadata(self):
        meta = parse_xpkg(PKG_FILE)
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_valid_xvm_node_kinds(meta)
        assert_config_registers_package_name(meta)
        assert meta.spec == "2"
        assert meta.programs == ["pixi"]
        assert set(meta.platforms) == {"linux", "macosx", "windows"}

    def test_complete_official_resource_matrix(self):
        _lua(r'''
import = function() end
dofile(arg[1])
assert(#package.archs == 2)
assert(package.archs[1] == "x86_64" and package.archs[2] == "aarch64")
local au = assert(package.extensions.autoupdate)
assert(au.source == package.repo .. "/releases")
assert(au.resources.CN == nil)
local targets = {
    linux = "unknown-linux-musl.tar.gz",
    macosx = "apple-darwin.tar.gz",
    windows = "pc-windows-msvc.zip",
}
local hashes, count = {}, 0
for platform, target in pairs(targets) do
    local p = assert(package.xpm[platform])
    local version = p.latest.ref
    assert(p.deps == nil)
    local entry = assert(p[p.latest.ref])
    local arches = 0
    -- the template form keeps a digest table; the updater's explicit form a url and a digest per architecture
    local digests = {}
    for arch in pairs(entry.sha256 or entry) do
        digests[arch] = entry.sha256 and entry.sha256[arch] or entry[arch].sha256
    end
    for arch, hash in pairs(digests) do
        assert(arch == "x86_64" or arch == "aarch64")
        assert(#hash == 64 and hash:match("^%x+$") and not hashes[hash])
        hashes[hash] = true
        local official = package.repo .. "/releases/download/v" .. version .. "/pixi-" .. arch .. "-" .. target
        local installed_url = p.source:gsub("%${version}", p.latest.ref):gsub("%${arch}", arch)
        local updated_url = au.resources.GLOBAL.url[platform][arch]:gsub("%${tag}", "v" .. version)
        assert(installed_url == official and updated_url == official)
        arches, count = arches + 1, count + 1
    end
    assert(arches == 2)
end
assert(count == 6)
''')

    @pytest.mark.parametrize("target", ["linux", "macosx", "windows"])
    def test_landing_and_missing_payload_failure(self, target):
        # Run the actual shared payload checker and shell quoting code. A
        # successful extraction command without its promised file must fail.
        _lua(r'''
import = function() end
dofile(arg[1])
local target = "''' + target + r'''"
local win = target == "windows"
local dir = "/isolated home/payload"
local archive = win and "C:\\cache dir\\pixi-aarch64-pc-windows-msvc.zip"
    or "/cache dir/pixi-aarch64-" .. (target == "linux" and "unknown-linux-musl" or "apple-darwin") .. ".tar.gz"
local exe = win and "pixi.exe" or "pixi"
local files, commands, materialize = {}, {}, true
pkginfo = {
    install_file = function() return archive end,
    install_dir = function() return dir end,
    name = function() return "pixi" end,
}
os.host = function() return win and "windows" or "linux" end
os.getenv = function(key) assert(key == "SystemRoot"); return "C:/Windows" end
os.isfile = function(path) return files[path] == true end
os.tryrm = function(path)
    assert(path == dir)
    files = {}
end
fs = { mkdir_p = function(path) assert(path == dir) end }
log = { info = function() end }
winpath = { native = function(path) return path:gsub("/", "\\") end }
system = { exec = function(command)
    commands[#commands + 1] = command
    if materialize then files[dir .. "/" .. exe] = true end
end }
payload = dofile("libs/payload.lua")
shell = dofile("libs/shell.lua")
assert(not installed(), "an empty payload is not installed")
assert(install())
assert(installed())
assert(files[dir .. "/" .. exe])
if win then
    assert(#commands == 1)
    assert(commands[1]:find("C:\\Windows\\System32\\tar.exe -xf", 1, true) == 1)
    assert(not commands[1]:find("strip-components", 1, true), "zip is flat")
else
    assert(#commands == 2)
    assert(commands[1] == "'tar' '-xzf' '" .. archive .. "' '-C' '" .. dir .. "'")
    assert(commands[2] == "'chmod' '+x' '" .. dir .. "/pixi'")
end
materialize = false
local ok, err = pcall(install)
assert(not ok and err:find("files missing", 1, true) and err:find(exe, 1, true))
assert(not installed())
archive = ""
ok, err = pcall(install)
assert(not ok and err:find("install_file is empty", 1, true))
''')

    def test_routing_and_removal(self):
        _lua(r'''
import = function() end
dofile(arg[1])
pkginfo = { install_dir = function() return "/isolated payload" end }
local added, removed = 0, 0
xvm = {
    add = function(name, options)
        assert(name == "pixi" and options.bindir == "/isolated payload")
        added = added + 1
    end,
    remove = function(name) assert(name == "pixi"); removed = removed + 1 end,
}
assert(config() and added == 1)
assert(uninstall() and removed == 1)
''')


@pytest.mark.isolation
class TestIsolation:
    def test_no_host_environment_mutation(self):
        for check in (
            assert_no_bashrc_modification, assert_no_direct_path_modification,
            assert_no_direct_pkg_manager, assert_no_exec_xvm, assert_uses_new_api,
        ):
            check(PKG_FILE)
        source = (ROOT / PKG_FILE).read_text()
        assert not re.search(r"\b(?:path\.|os\.host\(|os\.setenv\(|os\.addenv\(|raise\()", source)
        imports = re.findall(r'import\("([^"]+)"\)', source)
        assert set(imports) <= {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.xvm",
            "xim.pkgindex.payload", "xim.pkgindex.shell",
        }


@pytest.mark.index
class TestIndex:
    def test_registration(self):
        assert_xim_add_succeeds(PKG_FILE)


@pytest.mark.lifecycle
class TestLifecycle:
    def test_install(self):
        assert_install_succeeds(under_test("pixi", VERSION), timeout=180)


@pytest.mark.verify
class TestVerify:
    def test_offline_workspace(self, tmp_path):
        suffix = ".exe" if os.name == "nt" else ""
        shim = next((path for name in ("current", "default")
                     if (path := Path(xlings_home()) / "subos" / name / "bin" / ("pixi" + suffix)).is_file()), None)
        assert shim is not None, "missing Pixi xvm shim"
        home = tmp_path / "home"
        home.mkdir()
        env = {key: value for key, value in os.environ.items()
               if not key.startswith(("XLINGS_", "XVM_", "XIM_"))}
        env.update(XLINGS_HOME=xlings_home(), HOME=str(home), USERPROFILE=str(home),
                   PIXI_HOME=str(tmp_path / "pixi-home"),
                   XDG_CONFIG_HOME=str(home / "config"), XDG_CACHE_HOME=str(home / "cache"),
                   XDG_DATA_HOME=str(home / "data"), PIXI_OFFLINE="true")
        version = subprocess.run([str(shim), "--version"], env=env, cwd=tmp_path,
                                 text=True, capture_output=True, timeout=30)
        assert version.returncode == 0, version.stderr
        assert f"pixi {VERSION}" in version.stdout
        workspace = tmp_path / "offline-workspace"
        result = subprocess.run([str(shim), "init", "--format", "pixi", str(workspace)],
                                env=env, cwd=tmp_path, text=True, capture_output=True, timeout=30)
        assert result.returncode == 0, result.stdout + result.stderr
        manifest = (workspace / "pixi.toml").read_text()
        assert '[workspace]' in manifest and 'name = "offline-workspace"' in manifest
        assert "[dependencies]" in manifest
        assert not (workspace / ".pixi" / "envs").exists(), "init must not solve or install packages"
