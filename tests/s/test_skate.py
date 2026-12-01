"""Official Skate resources and genuine offline text/binary key-value storage."""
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
    assert_valid_xvm_node_kinds,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "skate"
PKG_FILE = "pkgs/s/skate.lua"
ROOT = Path(__file__).resolve().parents[2]
VERSION = "1.1.0"


def run_lua(script):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    assert lua, "Lua is required to evaluate the recipe"
    result = subprocess.run([lua, "-", str(ROOT / PKG_FILE)], input=script,
                            capture_output=True, text=True, timeout=10)
    assert result.returncode == 0, result.stdout + result.stderr


def isolated_home():
    value = os.environ.get("XLINGS_HOME")
    assert value, "Use a throwaway XLINGS_HOME for index and native lifecycle tests"
    home = Path(value).resolve()
    assert home != (Path.home() / ".xlings").resolve(), "Do not test in the developer home"
    return home


def runtime_env():
    home = isolated_home()
    env = {key: value for key, value in os.environ.items()
           if not key.startswith("XLINGS_") or key.startswith("XLINGS_TEST_")}
    subos = os.environ.get("XLINGS_TEST_SUBOS", "default")
    env["XLINGS_HOME"] = str(home)
    env["XLINGS_BIN"] = str(home / "subos" / subos / "bin")
    env["XLINGS_SUBOS_LIB"] = str(home / "subos" / subos / "lib")
    env["XLINGS_SUBOS_LIBS"] = str(home / "subos" / subos / "lib")
    env["XLINGS_ACTIVE_SUBOS"] = subos
    return env


def run_xlings(*args):
    home = isolated_home()
    suffix = ".exe" if os.name == "nt" else ""
    binary = home / "bin" / ("xlings" + suffix)
    command = str(binary) if binary.is_file() else shutil.which("xlings")
    assert command, "xlings is required"
    result = subprocess.run([command, *args], capture_output=True, text=True,
                            encoding="utf-8", errors="replace", timeout=180, env=runtime_env())
    output = result.stdout + result.stderr
    assert result.returncode == 0 and "[error]" not in output.lower(), output
    return output


def register_recipe():
    home = isolated_home()
    shutil.copytree(ROOT / "libs", home / "data" / "xim-pkgindex-local" / "libs",
                    dirs_exist_ok=True)
    run_xlings("config", "--add-xpkg", str(ROOT / PKG_FILE))


def shim_path():
    base = Path(xlings_home()) / "subos"
    subos = os.environ.get("XLINGS_TEST_SUBOS")
    for name in ([subos] if subos else ["current", "default"]):
        directory = base / name / "bin"
        if directory.is_dir():
            return directory / ("skate.exe" if os.name == "nt" else "skate")
    pytest.fail("Missing active subos bin directory")


@pytest.fixture(scope="module")
def manager_home(tmp_path_factory):
    source_home = Path(xlings_home())
    executable = "xlings.exe" if os.name == "nt" else "xlings"
    source_binary = source_home / "bin" / executable
    if not source_binary.is_file():
        found = shutil.which("xlings")
        assert found, "xlings is required for native tests"
        source_binary = Path(found)
    root = tmp_path_factory.mktemp("skate-manager")
    home = root / "xlings"
    (home / "bin").mkdir(parents=True)
    (home / "subos" / "default" / "bin").mkdir(parents=True)
    (home / "subos" / "default" / "lib").mkdir()
    shutil.copy2(source_binary.resolve(), home / "bin" / executable)
    source_index = source_home / "data" / "xim-pkgindex"
    if source_index.is_dir():
        shutil.copytree(source_index, home / "data" / "xim-pkgindex")
        shutil.copytree(ROOT / "libs", home / "data" / "xim-pkgindex" / "libs",
                        dirs_exist_ok=True)
    with pytest.MonkeyPatch.context() as patch:
        patch.setenv("XLINGS_HOME", str(home))
        patch.setenv("XLINGS_TEST_SUBOS", "default")
        for variable in ("HOME", "USERPROFILE", "XDG_CONFIG_HOME", "XDG_DATA_HOME",
                         "XDG_CACHE_HOME", "APPDATA", "LOCALAPPDATA"):
            directory = root / variable.lower()
            directory.mkdir()
            patch.setenv(variable, str(directory))
        try:
            if not source_index.is_dir():
                run_xlings("update", "--yes", "--agent")
            yield home
        finally:
            shutil.rmtree(root)


@pytest.fixture(scope="module")
def installed_skate(manager_home):
    register_recipe()
    target = under_test(PKG, os.environ.get("XLINGS_TEST_VERSION", VERSION))
    run_xlings("install", target, "--yes", "--agent")
    shim = shim_path()
    executable = "skate.exe" if os.name == "nt" else "skate"
    payloads = [p for p in (isolated_home() / "data" / "xpkgs").glob("*-x-skate/*")
                if (p / executable).is_file()]
    try:
        assert shim.is_file(), "Actual xvm shim is missing"
        assert payloads, "Install must produce the real payload"
        for directory in payloads:
            assert (directory / "LICENSE").is_file()
            assert (directory / "README.md").is_file()
        yield shim
    finally:
        run_xlings("remove", target, "--yes", "--agent")
        assert not shim.exists() and not shim.is_symlink()
        assert all(not p.exists() for p in payloads)
        registry = json.loads((shim.parent.parent / ".xlings.json").read_text(encoding="utf-8"))
        assert not (registry.get("workspace") or {}).get(PKG)


@pytest.fixture
def local_store(installed_skate, tmp_path):
    env = runtime_env()
    for variable, child in {
        "HOME": "home", "USERPROFILE": "home", "XDG_DATA_HOME": "data",
        "XDG_CONFIG_HOME": "config", "XDG_CACHE_HOME": "cache",
        "APPDATA": "appdata", "LOCALAPPDATA": "localappdata", "SKATE_STORE": "store",
    }.items():
        directory = tmp_path / child
        directory.mkdir(exist_ok=True)
        env[variable] = str(directory)
    env["NO_COLOR"] = "1"

    def run(*args, data=None, success=True):
        result = subprocess.run([str(installed_skate), *args], env=env, cwd=tmp_path,
                                input=data, capture_output=True, timeout=10)
        if success:
            assert result.returncode == 0, result.stdout + result.stderr
        return result

    return run, Path(env["SKATE_STORE"])


class TestStatic:
    @pytest.mark.static
    def test_metadata(self):
        meta = parse_xpkg(PKG_FILE)
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_valid_xvm_node_kinds(meta)
        assert_config_registers_package_name(meta)
        assert_no_typos(PKG_FILE)

    @pytest.mark.static
    def test_official_matrix_and_autoupdate(self):
        run_lua(r'''
function import() end
assert(loadfile(arg[1]))()
assert(package.spec == "2" and package.name == "skate")
assert(package.repo == "https://github.com/charmbracelet/skate")
assert(package.xvm_enable and package.programs[1] == "skate")
assert(table.concat(package.archs, ",") == "x86_64,aarch64")
local expected = {
    linux = {"Linux", "tar.gz", x86_64 = "7bfb03f62dcb1c76a7dec55403b897a5b176da78bb9dfc783e678f03d0aae8ca", aarch64 = "bb8b413929f4b17d87ec84920316151dbd14090331a7a8fa90958daa4c65a12c"},
    macosx = {"Darwin", "tar.gz", x86_64 = "7ba15cdb3a1701a630c4dad31b0345d9b950955d5ad26df57ed7418bca6823bc", aarch64 = "4d5502c93c2dcd281477d80f734d08ec5fee1074e413b68cb58fc3e233d690e8"},
    windows = {"Windows", "zip", x86_64 = "c7378f0192c0cb0aaa07cd1057453e644d0be2101139d66ae20d28b48b6b8b52"},
}
local update = package.extensions.autoupdate
assert(update.source == package.repo .. "/releases")
assert(update.resources.CN == nil)
for platform, target in pairs(expected) do
    local p = assert(package.xpm[platform])
    assert(p.latest.ref == "1.1.0")
    local entry = p["1.1.0"]
    for _, arch in ipairs(package.archs) do
        assert(entry.sha256[arch] == target[arch])
        local template = update.resources.GLOBAL.url[platform][arch]
        if target[arch] then
            local alias = arch == "aarch64" and "arm64" or "x86_64"
            assert(entry.arch_alias[arch] == alias)
            local url = p.source:gsub("%${version}", "1.1.0"):gsub("%${arch_alias}", alias)
            assert(url == package.repo .. "/releases/download/v1.1.0/skate_1.1.0_" .. target[1] .. "_" .. alias .. "." .. target[2])
            assert(template:gsub("%${tag}", "v1.1.0"):gsub("%${version}", "1.1.0") == url)
        else
            assert(template == nil and entry.arch_alias[arch] == nil)
        end
    end
end
''')

    @pytest.mark.static
    def test_payload_hooks(self):
        run_lua(r'''
function import() end
assert(loadfile(arg[1]))()
local archive, present, unpacked, registered, removed
pkginfo = { install_file = function() return archive end, install_dir = function() return "/owned/skate" end }
payload = {
    present = function(files) assert(files[1] == present); return false end,
    unpack = function(opt) unpacked = opt; return true end,
    require = function(files) assert(files[1] == present and files[2] == "LICENSE" and files[3] == "README.md"); return true end,
}
xvm = {
    add = function(name, opt) assert(name == "skate" and opt.bindir == "/owned/skate"); registered = true end,
    remove = function(name) assert(name == "skate"); removed = true end,
}
local getenv = os.getenv
os.getenv = function() return nil end
for _, suffix in ipairs({"Linux_x86_64.tar.gz", "Darwin_arm64.tar.gz", "Windows_x86_64.zip"}) do
    archive = "/cache/skate_1.1.0_" .. suffix
    present = suffix:match("%.zip$") and "skate.exe" or "skate"
    assert(installed() == false)
    assert(install())
    assert(unpacked.strip == 1 and unpacked.extracted == "skate_1.1.0_" .. suffix:gsub("%.tar%.gz$", ""):gsub("%.zip$", ""))
end
assert(config() and registered)
assert(uninstall() and removed)
os.getenv = getenv
''')


class TestIsolation:
    @pytest.mark.isolation
    def test_subos_compliance(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        source = (ROOT / PKG_FILE).read_text()
        assert set(re.findall(r'import\("([^"]+)"\)', source)) == {
            "xim.libxpkg.pkginfo", "xim.libxpkg.xvm", "xim.pkgindex.payload",
        }
        assert not re.search(r'\b(?:path\.|os\.(?:host|curdir|execv)\(|is_host\(|raise\()', source)
        assert "system.exec" not in source and "os.exec" not in source


class TestIndex:
    @pytest.mark.index
    def test_register_and_search(self, manager_home):
        register_recipe()
        assert PKG in run_xlings("search", under_test(PKG), "--agent")


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_native_version(self, installed_skate):
        result = subprocess.run([str(installed_skate), "--version"], capture_output=True,
                                text=True, timeout=10, env=runtime_env())
        assert result.returncode == 0, result.stdout + result.stderr
        assert os.environ.get("XLINGS_TEST_VERSION", VERSION) in result.stdout


class TestVerify:
    @pytest.mark.verify
    def test_offline_crud_and_databases(self, local_store):
        run, store = local_store
        run("set", "Kitty@pets", "meow 猫")
        assert run("get", "kitty@pets").stdout.decode() == "meow 猫"
        run("set", "kitty@pets", "purr")
        assert run("get", "kitty@pets").stdout == b"purr"
        run("set", "dog@pets", "woof")
        assert run("list", "@pets", "-k").stdout.splitlines() == [b"dog", b"kitty"]
        assert run("list", "@pets", "-r", "-d", "=").stdout.splitlines() == [b"kitty=purr", b"dog=woof"]
        assert b"@pets" in run("list-dbs").stdout.splitlines()
        assert (store / "pets").is_dir()
        run("delete", "kitty@pets")
        assert run("get", "kitty@pets", success=False).returncode != 0
        assert run("list", "@pets", "-k").stdout.splitlines() == [b"dog"]

    @pytest.mark.verify
    def test_binary_roundtrip_and_store_override(self, local_store, tmp_path):
        run, store = local_store
        binary = bytes(range(256)) + b"\x00\n\xffskate"
        other = tmp_path / "explicit-store"
        run("--store", str(other), "set", "blob@binary", data=binary)
        assert run("--store", str(other), "get", "blob@binary").stdout == binary
        assert (other / "binary").is_dir()
        assert not (store / "binary").exists(), "--store must override SKATE_STORE"
