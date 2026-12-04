"""Portable Volta package registration, installation, and offline behavior."""
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tarfile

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
    assert_xim_add_succeeds,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "volta"
PKG_FILE = "pkgs/v/volta.lua"
VERSION = "2.0.2"
ROOT = Path(__file__).resolve().parents[2]


def _run_lua(script, *args):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter unavailable")
    result = subprocess.run(
        [lua, "-", *args], input=script, text=True, capture_output=True,
        cwd=ROOT, timeout=15,
    )
    assert result.returncode == 0, result.stdout + result.stderr
    return result.stdout


def _isolated_env():
    assert os.environ.get("XLINGS_HOME"), "Volta integration needs a throwaway XLINGS_HOME"
    env = {key: value for key, value in os.environ.items()
           if not key.startswith("XLINGS_") or key in (
               "XLINGS_HOME", "XLINGS_TEST_SUBOS", "XLINGS_TEST_VERSION",
           )}
    home = Path(xlings_home()).resolve()
    subos = os.environ.get("XLINGS_TEST_SUBOS", "default")
    root = home / "subos" / subos
    assert root.resolve().is_relative_to(home), "SubOS must stay inside the isolated xlings home"
    env.update({
        "XLINGS_ACTIVE_SUBOS": subos,
        "XLINGS_BIN": str(root / "bin"),
        "XLINGS_SUBOS_LIB": str(root / "lib"),
        "XLINGS_SUBOS_LIBS": str(root / "lib"),
    })
    return env


def _xlings(*args):
    env = _isolated_env()
    suffix = ".exe" if os.name == "nt" else ""
    executable = Path(xlings_home()) / "bin" / ("xlings" + suffix)
    if not executable.is_file():
        executable = shutil.which("xlings")
    assert executable, "Native xlings executable required"
    if args and args[0] in ("install", "remove"):
        args = (*args, "--subos", env["XLINGS_ACTIVE_SUBOS"])
    result = subprocess.run(
        [str(executable), *args], env=env, capture_output=True, text=True, timeout=300,
    )
    assert result.returncode == 0, result.stdout + result.stderr
    assert "[error]" not in result.stdout + result.stderr, result.stdout + result.stderr
    return result.stdout


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_metadata(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert meta.spec == "2"
        assert_valid_type(meta)
        assert_valid_xvm_node_kinds(meta)
        assert_config_registers_package_name(meta)
        assert_no_typos(PKG_FILE)

    @pytest.mark.static
    def test_complete_release_matrix_hashes_and_autoupdate(self):
        _run_lua(r'''
import = function() end
assert(loadfile(arg[1]))()
assert(package.name == "volta" and package.spec == "2")
assert(package.archs[1] == "x86_64" and package.archs[2] == "aarch64")
assert(#package.programs == 1 and package.programs[1] == "volta")
local au = package.extensions.autoupdate
assert(au.source == "https://github.com/volta-cli/volta/releases")
assert(au.resources.GLOBAL.required == true)
local matrix = {
  linux = { x86_64 = "volta-2.0.2-linux.tar.gz", aarch64 = "volta-2.0.2-linux-arm.tar.gz" },
  macosx = { x86_64 = "volta-2.0.2-macos.tar.gz", aarch64 = "volta-2.0.2-macos.tar.gz" },
  windows = { x86_64 = "volta-2.0.2-windows.zip", aarch64 = "volta-2.0.2-windows-arm64.zip" },
}
local hashes = {
  linux = {
    x86_64 = "6cec054c911fb925b629a09455775af6e95dc0f5694a4c28b63979ab9ef18037",
    aarch64 = "1eb92f8b711753aa576352b2e580b2f3fdadeab8664929ca1da3d0de65448517",
  },
  macosx = {
    x86_64 = "57f7b51d6fb975f5c48b5ddf68f75103055e19fd822e3e2ce58d2be6ab78977d",
    aarch64 = "57f7b51d6fb975f5c48b5ddf68f75103055e19fd822e3e2ce58d2be6ab78977d",
  },
  windows = {
    x86_64 = "d7678a485e2fc9b1a3f7e9da256d8b88a97d7e4c45e63701c4874f6c2a587e0f",
    aarch64 = "a996918b7a7bf2af9ceffce005208943f4eeaf779757ca73f5dfaa91a0072ad7",
  },
}
for platform, arches in pairs(matrix) do
  local section = assert(package.xpm[platform])
  assert(section.latest.ref == "2.0.2")
  local entry = assert(section["2.0.2"])
  local auto = au.resources.GLOBAL.url[platform]
  for arch, filename in pairs(arches) do
    local resource = assert(entry[arch], platform .. "/" .. arch)
    assert(resource.sha256 == hashes[platform][arch])
    assert(#resource.sha256 == 64 and resource.sha256:match("^[0-9a-f]+$"))
    assert(resource.url:sub(-#filename) == filename)
    assert(auto[arch]:find("${tag}", 1, true) and auto[arch]:find("${version}", 1, true))
    local resolved = auto[arch]:gsub("%${tag}", "v2.0.2"):gsub("%${version}", "2.0.2")
    assert(resolved == resource.url, "updater and runtime URL mismatch: " .. platform .. "/" .. arch)
  end
end
assert(package.xpm.windows["2.0.2"].aarch64.url:sub(-#"windows-arm64.zip") == "windows-arm64.zip")
''', PKG_FILE)

    @pytest.mark.static
    @pytest.mark.skipif(os.name == "nt", reason="POSIX filesystem harness")
    @pytest.mark.parametrize("mode", ["archive", "directory", "flat", "zip-flat", "missing-shim"])
    def test_payload_landing(self, tmp_path, mode):
        cache = tmp_path / "download user's $HOME"
        cache.mkdir()
        destination = tmp_path / "install user's $HOME" / VERSION
        suffix = ".exe" if mode == "zip-flat" else ""
        files = [name + suffix for name in ("volta", "volta-shim", "volta-migrate")]
        source = tmp_path / "source"
        source.mkdir()
        for name in files:
            (source / name).write_text("#!/bin/sh\nprintf 'payload-ok\\n'\n", encoding="utf-8")
        archive = cache / ("volta.zip" if suffix else "volta.tar.gz")
        if mode == "archive":
            with tarfile.open(archive, "w:gz") as tar:
                for name in files:
                    tar.add(source / name, arcname=name)
        elif mode == "directory":
            shutil.copytree(source, cache / "volta")
        else:
            for name in files:
                if mode != "missing-shim" or name != "volta-shim":
                    shutil.copyfile(source / name, cache / name)
        (cache / "unrelated").write_text("other package", encoding="utf-8")
        # Native Windows separators must still locate an already-expanded ZIP.
        archive_arg = str(archive).replace("/", "\\") if suffix else str(archive)
        _run_lua(r'''
import = function() end
os.host = function() return "linux" end
shell = assert(loadfile("libs/shell.lua"))()
local function execute(cmd)
    local ok = os.execute(cmd)
    assert(ok == true or ok == 0, cmd)
end
system = {exec = execute}
os.isfile = function(path)
    local file = io.open(path, "rb")
    if file then file:close(); return true end
    return false
end
os.isdir = function(path)
    local ok = os.execute("test -d " .. shell.quote(path))
    return ok == true or ok == 0
end
os.tryrm = function(path) execute("rm -rf " .. shell.quote(path)) end
os.mv = function(src, dst) assert(os.rename(src, dst)) end
fs = {mkdir_p = function(path) execute("mkdir -p " .. shell.quote(path)) end}
pkginfo = {
    name = function() return "volta" end,
    install_file = function() return arg[2] end,
    install_dir = function() return arg[3] end,
}
payload = assert(loadfile("libs/payload.lua"))()
dofile(arg[1])
assert(not installed())
local ok, err = pcall(install)
if arg[4] == "missing-shim" then
    assert(not ok and tostring(err):find("volta-shim", 1, true), tostring(err))
    assert(not installed())
else
    assert(ok, err)
    assert(installed())
end
''', PKG_FILE, archive_arg, destination, mode)
        assert (cache / "unrelated").read_text(encoding="utf-8") == "other package"
        if mode == "missing-shim":
            assert (cache / "volta").is_file(), "partial payload must not be consumed"
        else:
            assert {path.name for path in destination.iterdir()} == set(files)
            for name in files:
                assert (destination / name).read_bytes() == (source / name).read_bytes()
            if not suffix:
                result = subprocess.run([str(destination / "volta")], capture_output=True,
                                        text=True, check=True, timeout=5)
                assert result.stdout == "payload-ok\n"



class TestIsolation:
    @pytest.mark.isolation
    def test_no_global_setup_or_environment_changes(self):
        source = (ROOT / PKG_FILE).read_text(encoding="utf-8")
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        assert "volta setup" not in source
        assert not re.search(r'xvm\.add\("(?:node|npm|npx|yarn|pnpm)"', source)
        assert not re.search(r'os\.(?:setenv|addenv)\s*\(\s*["\'](?:PATH|VOLTA_HOME)', source)


class TestIndex:
    @pytest.mark.index
    def test_registration(self):
        _isolated_env()
        assert_xim_add_succeeds(PKG_FILE)
        shutil.copytree(ROOT / "libs", Path(xlings_home()) / "data" / "xim-pkgindex-local" / "libs", dirs_exist_ok=True)


@pytest.fixture(scope="module")
def installed_volta():
    assert os.environ.get("XLINGS_HOME"), "Set a throwaway XLINGS_HOME"
    home = Path(xlings_home())
    shutil.copytree(ROOT / "libs", home / "data" / "xim-pkgindex-local" / "libs", dirs_exist_ok=True)
    subos = os.environ.get("XLINGS_TEST_SUBOS", "default")
    suffix = ".exe" if os.name == "nt" else ""
    shim = home / "subos" / subos / "bin" / ("volta" + suffix)
    namespace = under_test(PKG).split(":", 1)[0]
    version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
    directory = home / "data" / "xpkgs" / f"{namespace}-x-{PKG}" / version
    target = under_test(PKG, version)
    _xlings("install", target, "--yes", "--agent")
    try:
        assert shim.is_file(), f"Missing Volta route: {shim}"
        assert all((directory / file).is_file() for file in ("volta" + suffix, "volta-shim" + suffix, "volta-migrate" + suffix))
        yield shim, directory, target
    finally:
        _xlings("remove", target, "--yes", "--agent")
        assert not shim.exists() and not shim.is_symlink(), "uninstall left the Volta shim"
        assert not directory.exists(), "uninstall left Volta payload"


@pytest.fixture
def volta_cli(installed_volta, tmp_path):
    shim, _, _ = installed_volta
    home = tmp_path / "home"
    volta_home = tmp_path / "volta-home"
    xdg = tmp_path / "xdg"
    for directory in (home, volta_home, xdg, tmp_path / "project"):
        directory.mkdir(parents=True, exist_ok=True)
    env = {key: value for key, value in _isolated_env().items()
           if key not in {"VOLTA_HOME", "VOLTA_FEATURE_PNPM", "VOLTA_FEATURE_YARN"}}
    env.update({"HOME": str(home), "USERPROFILE": str(home), "VOLTA_HOME": str(volta_home),
                "XDG_CONFIG_HOME": str(xdg), "XDG_CACHE_HOME": str(tmp_path / "cache"),
                "XDG_DATA_HOME": str(tmp_path / "data"), "TMPDIR": str(tmp_path)})
    package = tmp_path / "project" / "package.json"
    package.write_text(json.dumps({"name": "volta-offline-test", "version": "1.0.0",
                                   "volta": {"node": "20.1.0", "npm": "10.1.0"}}), encoding="utf-8")

    def run(*args):
        return subprocess.run([str(shim), *args], cwd=package.parent, env=env,
                              stdin=subprocess.DEVNULL, capture_output=True, text=True, timeout=30)
    return run, tmp_path, package


class TestVerify:
    @pytest.mark.verify
    def test_cli_works_without_touching_host_config(self, volta_cli):
        run, scratch, _ = volta_cli
        version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        result = run("--version")
        assert result.returncode == 0, result.stdout + result.stderr
        assert version in result.stdout + result.stderr
        for args in (("list",), ("list", "all")):
            result = run(*args)
            assert result.returncode == 0, result.stdout + result.stderr
        assert (scratch / "volta-home" / "layout.v4").is_file()
        assert not list((scratch / "home").glob(".*rc"))
        assert not list((scratch / "home").glob(".profile"))
        assert not (ROOT / "volta-home").exists()

    @pytest.mark.verify
    def test_offline_project_pin_resolution(self, volta_cli):
        run, scratch, package = volta_cli
        result = run("list", "--current", "--format", "plain")
        assert result.returncode == 0, result.stdout + result.stderr
        assert result.stdout.splitlines() == [
            f"runtime node@20.1.0 (current @ {package})",
            f"package-manager npm@10.1.0 (current @ {package})",
        ]
        assert not (scratch / "volta-home" / "tools" / "image" / "node" / "20.1.0").exists()
        assert json.loads(package.read_text(encoding="utf-8"))["volta"]["node"] == "20.1.0"
        assert not (ROOT / "package.json").exists()
