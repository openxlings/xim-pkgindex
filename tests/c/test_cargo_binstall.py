"""cargo-binstall contracts and offline CLI checks; never install a crate."""
import io
import os
from pathlib import Path
import re
import shutil
import subprocess
import tarfile
import zipfile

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
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "cargo-binstall"
PKG_FILE = "pkgs/c/cargo-binstall.lua"
VERSION = "1.29.0"
ROOT = Path(__file__).resolve().parents[2]


def run_lua(script, *args):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter is unavailable")
    return subprocess.run(
        [lua, "-", *map(str, args)], input=script, text=True,
        capture_output=True, cwd=ROOT, check=True,
    ).stdout


class TestStatic:
    @pytest.mark.static
    def test_metadata(self):
        meta = parse_xpkg(PKG_FILE)
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_no_typos(PKG_FILE)
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)
        assert meta.spec == "2"
        assert meta.programs == [PKG]
        assert set(meta.platforms) == {"linux", "macosx", "windows"}

    @pytest.mark.static
    def test_resource_matrix(self):
        run_lua('''
import = function() end
dofile(arg[1])
assert(package.licenses[1] == "GPL-3.0-only")
local auto = package.extensions.autoupdate
assert(auto.source == "https://github.com/cargo-bins/cargo-binstall/releases")
assert(auto.resources.GLOBAL.required == true and not auto.resources.CN)
local targets = {linux = "unknown-linux-musl.tgz", macosx = "apple-darwin.zip",
                 windows = "pc-windows-msvc.zip"}
for platform, target in pairs(targets) do
    local section = package.xpm[platform]
    assert(section.latest.ref == "1.29.0")
    if platform == "windows" then
        assert(section.deps.runtime[1] == "xim:vcruntime")
        assert(not section[section.latest.ref].sha256.aarch64)
        assert(not auto.resources.GLOBAL.url.windows.aarch64)
    else
        assert(not section.deps, "standalone CLI must not require Cargo or Rust")
    end
    local version = section[section.latest.ref]
    local arches = platform == "windows" and {"x86_64"} or {"x86_64", "aarch64"}
    for _, arch in ipairs(arches) do
        local hash = version.sha256[arch]
        assert(#hash == 64 and hash:match("^%x+$"))
        local expected = "https://github.com/cargo-bins/cargo-binstall/releases/download/v"
            .. section.latest.ref .. "/cargo-binstall-" .. arch .. "-" .. target
        local resolved = section.source:gsub("%${version}", section.latest.ref)
            :gsub("%${arch}", arch)
        assert(resolved == expected)
        assert(auto.resources.GLOBAL.url[platform][arch]:gsub("%${tag}", "v" .. section.latest.ref)
            == expected)
    end
end
''', ROOT / PKG_FILE)

    @pytest.mark.static
    @pytest.mark.parametrize("extension", ["tgz", "zip"])
    def test_flat_archive_and_missing_binary(self, tmp_path, extension):
        archive = tmp_path / f"cargo-binstall-test.{extension}"
        content = b"#!/bin/sh\nexit 0\n"
        if extension == "tgz":
            with tarfile.open(archive, "w:gz") as bundle:
                info = tarfile.TarInfo("cargo-binstall")
                info.size = len(content)
                bundle.addfile(info, io.BytesIO(content))
        else:
            with zipfile.ZipFile(archive, "w") as bundle:
                bundle.writestr("cargo-binstall", content)
        destination = tmp_path / "home with spaces" / "installed"
        run_lua('''
local root, archive, dest = arg[1], arg[2], arg[3]
local function exec(command)
    assert(os.execute(command), "failed command: " .. command)
end
pkginfo = {install_file = function() return archive end,
           install_dir = function() return dest end,
           name = function() return "cargo-binstall" end}
system = {exec = exec}
fs = {mkdir_p = function(p) exec("mkdir -p " .. string.format("%q", p)) end}
log = {info = function() end}
import = function(name)
    if name == "xim.pkgindex.payload" then payload = dofile(root .. "/libs/payload.lua") end
    if name == "xim.pkgindex.shell" then shell = dofile(root .. "/libs/shell.lua") end
end
os.host = function() return "linux" end
os.getenv = function() return nil end
os.isfile = function(p)
    local f = io.open(p, "rb")
    if not f then return false end
    f:close()
    return true
end
os.tryrm = function(p) exec("rm -rf " .. string.format("%q", p)) end
dofile(root .. "/pkgs/c/cargo-binstall.lua")
assert(not installed())
assert(install() and installed())
assert(os.remove(dest .. "/cargo-binstall"))
assert(not installed(), "missing executable must invalidate the payload")
local ok, err = pcall(payload.require, {"cargo-binstall"})
assert(not ok and err:match("files missing") and err:match("cargo%-binstall"))
local registered, removed = {}, {}
xvm = {add = function(name, opts) registered[name] = opts end,
       remove = function(name) removed[name] = true end}
assert(config())
assert(registered["cargo-binstall"].bindir == dest)
assert(not registered.cargo, "must never replace Cargo")
assert(uninstall() and removed["cargo-binstall"] and not removed.cargo)
''', ROOT, archive, destination)

    @pytest.mark.static
    def test_windows_requires_app_local_runtime(self, tmp_path):
        run_lua('''
local root, temp = arg[1], arg[2]
local dest, provider = temp .. "/installed", temp .. "/runtime"
local function exec(command) assert(os.execute(command), command) end
local function put(path, text)
    local f = assert(io.open(path, "wb")); f:write(text); f:close()
end
exec("mkdir -p " .. string.format("%q", dest) .. " " .. string.format("%q", provider .. "/bin"))
pkginfo = {install_file = function() return temp .. "/cargo-binstall.zip" end,
           install_dir = function() return dest end,
           name = function() return "cargo-binstall" end,
           dep_install_dir = function(name) assert(name == "xim:vcruntime"); return provider end}
fs = {files = function(p)
    assert(p == provider .. "/bin")
    return {provider .. "/bin/vcruntime140.dll"}
end}
import = function(name)
    if name == "xim.pkgindex.payload" then payload = dofile(root .. "/libs/payload.lua") end
end
os.getenv = function(name) if name == "OS" then return "Windows_NT" end end
os.isfile = function(p)
    local f = io.open(p, "rb"); if not f then return false end; f:close(); return true
end
os.cp = function(a, b)
    local f = assert(io.open(a, "rb")); local bytes = f:read("*a"); f:close(); put(b, bytes)
end
dofile(root .. "/pkgs/c/cargo-binstall.lua")
-- Extraction itself is platform-native; exercise its artifact and actual CRT copy.
payload.unpack = function() put(dest .. "/cargo-binstall.exe", "exe") end
local ok, err = pcall(install)
assert(not ok and err:match("runtime provider file is missing"))
put(provider .. "/bin/vcruntime140.dll", "runtime bytes")
assert(not installed(), "runtime provider alone must not count as an installed application")
assert(install() and installed())
local f = assert(io.open(dest .. "/vcruntime140.dll", "rb"))
assert(f:read("*a") == "runtime bytes"); f:close()
assert(os.remove(dest .. "/vcruntime140.dll"))
assert(not installed(), "missing app-local runtime must invalidate installation")
''', ROOT, tmp_path)


class TestIsolation:
    @pytest.mark.isolation
    @pytest.mark.parametrize("check", [
        assert_no_exec_xvm, assert_no_bashrc_modification,
        assert_no_direct_path_modification, assert_no_direct_pkg_manager,
        assert_uses_new_api,
    ])
    def test_isolation(self, check):
        check(PKG_FILE)

    @pytest.mark.isolation
    def test_portable_hooks(self):
        source = (ROOT / PKG_FILE).read_text(encoding="utf-8")
        assert set(re.findall(r'import\("([^"]+)"\)', source)) == {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.xvm",
            "xim.pkgindex.payload", "xim.pkgindex.shell",
        }
        assert not re.search(r'\b(?:path\.|os\.host\(|is_host\(|raise\()', source)


class TestIndex:
    @pytest.mark.index
    def test_register(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test(PKG), timeout=240)


class TestVerify:
    def cli_environment(self, tmp_path):
        home = Path(xlings_home()).resolve()
        base = home / "subos"
        bindir = base / os.environ.get("XLINGS_TEST_SUBOS", "current") / "bin"
        if not bindir.is_dir():
            bindir = base / "default" / "bin"
        executable = bindir / (PKG + (".exe" if os.name == "nt" else ""))
        assert executable.is_file(), f"Missing executable shim: {executable}"
        env = os.environ.copy()
        env.update(HOME=str(tmp_path), USERPROFILE=str(tmp_path),
                   CARGO_HOME=str(tmp_path / "cargo"), XLINGS_HOME=str(home))
        env["PATH"] = str(bindir) + os.pathsep + env.get("PATH", "")
        return executable, env

    @pytest.mark.verify
    @pytest.mark.parametrize("args", [("-V",), ("binstall", "-V"), ("--help",)])
    def test_standalone_without_cargo(self, tmp_path, args):
        executable, env = self.cli_environment(tmp_path)
        env["PATH"] = str(tmp_path / "no-tools")
        result = subprocess.run([str(executable), *args], env=env, text=True,
                                capture_output=True, timeout=30)
        assert result.returncode == 0, result.stdout + result.stderr
        expected = "Usage: cargo-binstall" if args == ("--help",) else os.environ.get("XLINGS_TEST_VERSION", VERSION)
        assert expected in result.stdout
        assert not (tmp_path / "cargo").exists(), "informational commands must not write Cargo state"

    @pytest.mark.verify
    def test_cargo_subcommand_when_available(self, tmp_path):
        executable, env = self.cli_environment(tmp_path)
        cargo = shutil.which("cargo", path=env["PATH"])
        if not cargo:
            pytest.skip("Cargo is optional; standalone and forwarded subcommand arguments are tested separately")
        available = subprocess.run([cargo, "--version"], env=env, text=True,
                                   capture_output=True, timeout=30)
        if available.returncode != 0:
            pytest.skip("Cargo is not runnable in isolated HOME/CARGO_HOME: " + available.stderr.strip())
        result = subprocess.run([cargo, "binstall", "-V"], env=env, text=True,
                                capture_output=True, timeout=30)
        assert result.returncode == 0, result.stdout + result.stderr
        assert os.environ.get("XLINGS_TEST_VERSION", VERSION) in result.stdout
        assert not (tmp_path / "cargo").exists()
