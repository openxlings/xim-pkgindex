"""Goreman metadata, isolation, and real finite Procfile execution tests."""
import json
import os
from pathlib import Path
import re
import shlex
import shutil
import subprocess
import sys
import tempfile

import pytest

from tests.lib.assertions import (
    assert_config_registers_package_name,
    assert_no_bashrc_modification,
    assert_no_direct_path_modification,
    assert_no_direct_pkg_manager,
    assert_no_exec_xvm,
    assert_platform_supported,
    assert_required_fields,
    assert_uses_new_api,
    assert_valid_spec,
    assert_valid_type,
    assert_valid_xvm_node_kinds,
)
from tests.lib.platform_utils import under_test
from tests.lib.xlings_client import place_client
from tests.lib.xpkg_parser import parse_xpkg

ROOT = Path(__file__).resolve().parents[2]
RECIPE = ROOT / "pkgs/g/goreman.lua"
VERSION = "0.3.19"


def _lua(script):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter is unavailable")
    subprocess.run(
        [lua, "-", str(RECIPE)], input=script, text=True,
        capture_output=True, check=True, cwd=ROOT, timeout=10,
    )


class TestStatic:
    @pytest.mark.static
    def test_metadata(self):
        meta = parse_xpkg(str(RECIPE))
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert meta.spec == "2"
        assert_valid_type(meta)
        assert_valid_xvm_node_kinds(meta)
        assert_config_registers_package_name(meta)
        for platform in ("linux", "macosx", "windows"):
            assert_platform_supported(meta, platform)

    @pytest.mark.static
    def test_complete_release_matrix_and_updater(self):
        _lua(r'''
import = function() end
dofile(arg[1])
assert(package.name == "goreman" and package.programs[1] == "goreman")
assert(package.xvm_enable and package.licenses[1] == "MIT")
local auto = package.extensions.autoupdate
assert(auto.source == "https://github.com/mattn/goreman/releases")
assert(auto.resources.GLOBAL.required and auto.resources.CN == nil)
local hashes = {
    linux = {
        x86_64 = "3a295da503fc2113620c723f2be26f1322818f53575cf85c31a605d76e97f585",
        aarch64 = "c09b580cd8c1f8a3e90928e02608f3ead02c87656368261f7f0514f724507b93",
    },
    macosx = {
        x86_64 = "3e2e35c4b2472b95627bb52a431fcdd30d946fa94d17eb6a0c5e418a7ab39b72",
        aarch64 = "cb80f6956f9679f5d859db79c48ccd02ffbe8d6d26015e7d2cc7db50695c7d18",
    },
    windows = {
        x86_64 = "59efb8a30769e40cc597f2c3bfebf364750acc142396ab9e9e763840a3ab3052",
        aarch64 = "030d2fd99331a5c3d676ce0a822c077aba50fdb53d259c9e276c65f88b461f92",
    },
}
for platform, arches in pairs(hashes) do
    local p = assert(package.xpm[platform])
    assert(p.latest.ref == "0.3.19")
    local v = p["0.3.19"]
    for arch, hash in pairs(arches) do
        assert(v.sha256[arch] == hash)
        local alias = arch == "x86_64" and "amd64" or "arm64"
        assert(v.arch_alias[arch] == alias)
        local expected = "https://github.com/mattn/goreman/releases/download/v0.3.19/goreman_v0.3.19_"
            .. (platform == "macosx" and "darwin" or platform) .. "_" .. alias
            .. (platform == "linux" and ".tar.gz" or ".zip")
        assert(p.source:gsub("%${version}", "0.3.19"):gsub("%${arch_alias}", alias) == expected)
        assert(auto.resources.GLOBAL.url[platform][arch]:gsub("%${tag}", "v0.3.19") == expected)
    end
end
''')

    @pytest.mark.static
    def test_payload_hooks_require_real_files(self):
        _lua(r'''
import = function() end
winpath = assert(loadfile("libs/winpath.lua"))()
payload = assert(loadfile("libs/payload.lua"))()
log = {info = function() end}
dofile(arg[1])
local files, dirs, archive, executable, root
local destination = "/isolated/goreman/0.3.19"
local windows = false
pkginfo = {
    name = function() return "goreman" end,
    install_file = function() return archive end,
    install_dir = function() return destination end,
}
os.isfile = function(p) return files[p] == true end
os.isdir = function(p) return dirs[p] == true end
os.host = function() return windows and "windows" or "linux" end
os.tryrm = function() files = {} end
os.mv = function(src, dst)
    assert(src == "/cache/" .. root and dst == destination)
    for _, f in ipairs({executable, "LICENSE", "README.md"}) do files[dst .. "/" .. f] = true end
end
fs = {mkdir_p = function() end}
system = {exec = function(command)
    assert(windows and command:find("System32", 1, true) and command:find("tar.exe", 1, true))
    assert(command:find("--strip-components=1", 1, true))
    for _, f in ipairs({executable, "LICENSE", "README.md"}) do files[destination .. "/" .. f] = true end
end}
for _, platform in ipairs({"linux", "darwin", "windows"}) do
    for _, arch in ipairs({"amd64", "arm64"}) do
        windows = platform == "windows"
        executable = windows and "goreman.exe" or "goreman"
        root = "goreman_v0.3.19_" .. platform .. "_" .. arch
        archive = "/cache/" .. root .. (platform == "linux" and ".tar.gz" or ".zip")
        files, dirs = {}, {["/cache/" .. root] = not windows}
        assert(not installed())
        assert(install() and installed())
        files[destination .. "/LICENSE"] = nil
        assert(not installed())
        files[destination .. "/LICENSE"] = true
        files[destination .. "/" .. executable] = nil
        assert(not installed())
    end
end
xvm = {
    add = function(name, opt) assert(name == "goreman" and opt.bindir == destination) end,
    remove = function(name) assert(name == "goreman") end,
}
assert(config() and uninstall())
''')


class TestIsolation:
    @pytest.mark.isolation
    @pytest.mark.parametrize("check", [
        assert_no_exec_xvm, assert_no_bashrc_modification,
        assert_no_direct_path_modification, assert_no_direct_pkg_manager,
        assert_uses_new_api,
    ])
    def test_subos_policy(self, check):
        check(str(RECIPE))

    @pytest.mark.isolation
    def test_portable_api_and_library_path_policy(self):
        source = RECIPE.read_text(encoding="utf-8")
        assert set(re.findall(r'import\("([^"]+)"\)', source)) == {
            "xim.libxpkg.pkginfo", "xim.libxpkg.xvm", "xim.pkgindex.payload",
        }
        assert not re.search(r"\b(?:path\.|os\.host\(|is_host\(|raise\(|try\s*\{)", source)
        assert not re.search(r"(?:LD_LIBRARY_PATH|XLINGS_PROGRAM_LIBPATH|XLINGS_EXTRA_LIBPATH)\s*=", source)


@pytest.fixture(scope="module")
def isolated_home():
    """Never install in the invoking user's home, including when run outside CI."""
    xlings = shutil.which("xlings")
    assert xlings, "xlings is required for index/lifecycle/verify tests"
    with tempfile.TemporaryDirectory(prefix="goreman-xlings-") as tmp:
        home = Path(tmp)
        user_home = home / "user"
        user_home.mkdir()
        manager = home / "bin" / ("xlings.exe" if os.name == "nt" else "xlings")
        manager.parent.mkdir()
        place_client(manager.parent.parent)
        bindir = home / "subos/default/bin"
        env = {
            **os.environ, "XLINGS_HOME": tmp, "XLINGS_ACTIVE_SUBOS": "default",
            "XLINGS_BIN": str(bindir), "XLINGS_SUBOS_LIB": str(bindir.parent / "lib"),
            "XLINGS_SUBOS_LIBS": str(bindir.parent / "lib"),
            "HOME": str(user_home), "USERPROFILE": str(user_home),
            "XDG_CONFIG_HOME": str(home / "config"), "XDG_CACHE_HOME": str(home / "cache"),
            "XDG_DATA_HOME": str(home / "data"), "XDG_STATE_HOME": str(home / "state"),
            "BASH_ENV": os.devnull,
        }

        def run(*args):
            result = subprocess.run(
                [str(manager), *args], env=env, text=True, capture_output=True,
                timeout=180, cwd=ROOT,
            )
            assert result.returncode == 0, result.stdout + result.stderr
            assert "[error]" not in (result.stdout + result.stderr).lower(), result.stdout + result.stderr
            return result.stdout + result.stderr

        run("self", "init", "--home", tmp, "--agent")
        run("config", "--mirror", "GLOBAL", "--agent")
        run("update", "--yes", "--agent")
        for index in ("xim-pkgindex", "xim-pkgindex-local"):
            shutil.copytree(ROOT / "libs", home / "data" / index / "libs", dirs_exist_ok=True)
        run("config", "--add-xpkg", str(RECIPE))
        yield home, env, run


@pytest.fixture(scope="module")
def installed(isolated_home):
    home, env, run = isolated_home
    target = under_test("goreman", VERSION, home=str(home))
    namespace = target.split(":", 1)[0]
    run("install", target, "--subos", "default", "-y")
    try:
        suffix = ".exe" if os.name == "nt" else ""
        shims = list((home / "subos").glob(f"*/bin/goreman{suffix}"))
        assert shims and shims[0].is_file(), "installation must create a real xvm shim"
        payload = home / "data/xpkgs" / f"{namespace}-x-goreman" / VERSION
        assert (payload / f"goreman{suffix}").is_file()
        assert (payload / "LICENSE").is_file()
        yield shims[0], env, payload
    finally:
        run("remove", target, "--subos", "default", "-y")
        assert not (home / "data/xpkgs" / f"{namespace}-x-goreman" / VERSION).exists()
        assert not list((home / "subos").glob("*/bin/goreman*")), "owned shims must be removed"
        for config in (home / "subos").glob("*/.xlings.json"):
            workspace = json.loads(config.read_text(encoding="utf-8")).get("workspace") or {}
            assert "goreman" not in workspace, "owned workspace node must be removed"


class TestIndex:
    @pytest.mark.index
    def test_search(self, isolated_home):
        _, _, run = isolated_home
        assert "goreman" in run("search", "goreman")


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_payload_and_registration(self, installed):
        shim, _, payload = installed
        assert shim.is_file() and (payload / "README.md").is_file()


class TestVerify:
    @pytest.mark.verify
    def test_version(self, installed):
        shim, env, _ = installed
        result = subprocess.run([str(shim), "version"], env=env, capture_output=True, text=True, check=True, timeout=10)
        assert result.stdout.strip() == VERSION

    @pytest.mark.verify
    def test_finite_procfile_processes_and_environment(self, installed, tmp_path):
        shim, env, _ = installed
        script = tmp_path / "child.py"
        script.write_text(
            "import json, os, pathlib, sys\n"
            "name = sys.argv[1]\n"
            "data = {'name': name, 'port': os.environ['PORT'], 'token': os.environ['GOREMAN_TEST_TOKEN']}\n"
            "pathlib.Path(name + '.json').write_text(json.dumps(data), encoding='utf-8')\n"
            "print('completed-' + name, flush=True)\n",
            encoding="utf-8",
        )
        (tmp_path / ".env").write_text("GOREMAN_TEST_TOKEN=isolated-procfile\n", encoding="utf-8")
        command = subprocess.list2cmdline if os.name == "nt" else shlex.join
        (tmp_path / "Procfile").write_text(
            "".join(f"{name}: {command([sys.executable, str(script), name])}\n" for name in ("first", "second")),
            encoding="utf-8",
        )
        process = subprocess.Popen(
            [str(shim), "-rpc-server=false", "-logtime=false", "-b", "15400", "start"],
            cwd=tmp_path, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True,
        )
        try:
            output, _ = process.communicate(timeout=10)
            assert process.returncode == 0, output
            for index, name in enumerate(("first", "second")):
                assert f"completed-{name}" in output, output
                assert f"Terminating {name}" in output, output
                data = json.loads((tmp_path / f"{name}.json").read_text(encoding="utf-8"))
                assert data == {"name": name, "port": str(15400 + 100 * index), "token": "isolated-procfile"}
        finally:
            if process.poll() is None:
                process.terminate()
                try:
                    process.communicate(timeout=2)
                except subprocess.TimeoutExpired:
                    process.kill()
                    process.communicate(timeout=2)
