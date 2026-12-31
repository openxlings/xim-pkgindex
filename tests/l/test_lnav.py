"""Tests for lnav's official archive matrix and complete runtime payload."""
import os
from pathlib import Path
import re
import shutil
import subprocess

import pytest

from tests.lib.assertions import (
    assert_install_succeeds,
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
from tests.lib.xlings_client import place_client
from tests.lib.xpkg_parser import parse_xpkg

PKG_FILE = "pkgs/l/lnav.lua"
VERSION = "0.14.1"
ROOT = Path(__file__).resolve().parents[2]


def run_lua(script):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter unavailable")
    return subprocess.run(
        [lua, "-", str(ROOT / PKG_FILE)], input=script, text=True,
        capture_output=True, check=True, cwd=ROOT,
    ).stdout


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
        assert meta.programs == ["lnav"]

    @pytest.mark.static
    def test_exact_official_resources(self):
        run_lua('''
import = function() end
assert(loadfile(arg[1]))()
local expected = {
    linux = {
        x86_64 = {"linux-musl-x86_64", "ec1750f0a6962eed6bb85ad4249457894f190e961277c56d69c47eecce9e705e"},
        aarch64 = {"linux-musl-arm64", "e605ac855af193b5c7201e2fd94372febec931c5721b50fdf828b3e5af90c677"},
    },
    macosx = {
        aarch64 = {"aarch64-macos", "3b860ec5b2368e045a500c107006eee7077f9b66692dc17fcbf0b36a859f6631"},
    },
    windows = {
        x86_64 = {"windows-x86_64", "6eacbc1c540837cfef3bc555e985027d91638023462ecc96616c14ef49f521a1"},
    },
}
local auto = package.extensions.autoupdate
assert(auto.source == "https://github.com/tstack/lnav/releases")
assert(auto.resources.CN == nil)
local count = 0
for platform, arches in pairs(expected) do
    local p = package.xpm[platform]
    assert(p.latest.ref == "0.14.1")
    local v = p["0.14.1"]
    for arch, e in pairs(arches) do
        assert(v.arch_alias[arch] == e[1])
        assert(v.sha256[arch] == e[2] and #e[2] == 64)
        local url = package.xpm.source.GLOBAL:gsub("%${version}", "0.14.1"):gsub("%${arch_alias}", e[1])
        assert(auto.resources.GLOBAL.url[platform][arch]:gsub("%${version}", "0.14.1") == url)
        count = count + 1
    end
    for arch in pairs(v.sha256) do assert(arches[arch]) end
    for arch in pairs(v.arch_alias) do assert(arches[arch]) end
    for arch in pairs(auto.resources.GLOBAL.url[platform]) do assert(arches[arch]) end
end
assert(count == 4)
assert(package.xpm.windows["0.14.1"].sha256.aarch64 == nil)
assert(package.xpm.macosx["0.14.1"].sha256.x86_64 == nil)
''')

    @pytest.mark.static
    def test_payload_coverage_and_registration(self):
        run_lua('''
import = function() end
local files = {}
local windows = false
local added, removed, unpacked
pkginfo = {
    install_dir = function() return "/isolated/lnav" end,
    version = function() return "0.14.1" end,
    install_file = function() return windows and "lnav-0.14.1-windows-x86_64.zip" or "lnav-0.14.1-linux-musl-x86_64.zip" end,
}
payload = {
    present = function(list)
        for _, f in ipairs(list) do if not files[f] then return false end end
        return true
    end,
    require = function(list)
        for _, f in ipairs(list) do assert(files[f], "missing " .. f) end
    end,
    unpack = function(opt) unpacked = opt end,
}
xvm = {
    add = function(name, opt) added = {name, opt.bindir} end,
    remove = function(name) removed = name end,
}
assert(loadfile(arg[1]))()
local layouts = {
    {"lnav", "lnav.1", "NEWS.md", "README"},
    {"bin/lnav.exe", "bin/msys-2.0.dll", "share/man/man1/lnav.1"},
}
assert(not installed())
for i, list in ipairs(layouts) do
    windows = i == 2
    files = {}
    for _, f in ipairs(list) do files[f] = true end
    assert(installed())
    assert(install())
    assert(unpacked.extracted == "lnav-0.14.1" and unpacked.strip == 1)
    assert(config())
    assert(added[1] == "lnav")
    assert(added[2] == (windows and "/isolated/lnav/bin" or "/isolated/lnav"))
    for _, f in ipairs(list) do
        files[f] = nil
        assert(not installed(), "installed accepted missing " .. f)
        local ok, err = pcall(install)
        assert(not ok and tostring(err):find(f, 1, true), "install accepted missing " .. f)
        files[f] = true
    end
end
assert(uninstall() and removed == "lnav")
''')


class TestIsolation:
    @pytest.mark.isolation
    @pytest.mark.parametrize("check", [
        assert_no_exec_xvm, assert_no_bashrc_modification,
        assert_no_direct_path_modification, assert_no_direct_pkg_manager,
        assert_uses_new_api,
    ])
    def test_subos_policy(self, check):
        check(PKG_FILE)

    @pytest.mark.isolation
    def test_portable_hooks(self):
        source = (ROOT / PKG_FILE).read_text()
        assert set(re.findall(r'import\("([^"]+)"\)', source)) == {
            "xim.libxpkg.pkginfo", "xim.libxpkg.xvm", "xim.pkgindex.payload",
        }
        assert not re.search(r'\b(?:path\.|is_host\(|os\.host\(|raise\()', source)


class TestIndex:
    @pytest.mark.index
    def test_isolated_registration(self, tmp_path):
        real_xlings = shutil.which("xlings")
        if not real_xlings:
            pytest.skip("xlings unavailable")
        home = tmp_path / "xlings"
        home.mkdir()
        (home / "bin").mkdir()
        place_client(home)
        xlings = str(home / "bin/xlings")
        env = dict(os.environ, XLINGS_HOME=str(home), HOME=str(tmp_path))
        init = subprocess.run([xlings, "self", "init"], env=env,
                              capture_output=True, text=True, timeout=30)
        assert init.returncode == 0, init.stdout + init.stderr
        for index in ("xim-pkgindex", "xim-pkgindex-local"):
            destination = home / "data" / index
            destination.mkdir(parents=True, exist_ok=True)
            shutil.copytree(ROOT / "libs", destination / "libs", dirs_exist_ok=True)
        result = subprocess.run(
            [xlings, "config", "--add-xpkg", str(ROOT / PKG_FILE)],
            env=env, capture_output=True, text=True, timeout=45,
        )
        assert result.returncode == 0, result.stdout + result.stderr
        result = subprocess.run(
            [xlings, "search", under_test("lnav", home=str(home))], env=env,
            capture_output=True, text=True, timeout=45,
        )
        assert result.returncode == 0, result.stdout + result.stderr
        assert "lnav" in result.stdout


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test("lnav", VERSION))


class TestVerify:
    @pytest.mark.verify
    def test_version_and_headless_log(self, tmp_path):
        root = Path(xlings_home()) / "subos"
        name = "lnav.exe" if os.name == "nt" else "lnav"
        shim = next((root / sub / "bin" / name for sub in ("current", "default")
                     if (root / sub / "bin" / name).is_file()), None)
        assert shim is not None, "missing lnav shim"
        env = dict(os.environ, HOME=str(tmp_path), USERPROFILE=str(tmp_path),
                   XDG_CONFIG_HOME=str(tmp_path / "config"), TMPDIR=str(tmp_path))
        result = subprocess.run([str(shim), "-V"], env=env, capture_output=True, text=True, timeout=20)
        assert result.returncode == 0, result.stderr
        assert "lnav " + VERSION in result.stdout
        log = tmp_path / "input.log"
        log.write_text("2026-11-30T12:00:00Z INFO isolated-lnav-check\n")
        result = subprocess.run([str(shim), "-n", "-N", str(log)], env=env,
                                capture_output=True, text=True, timeout=20)
        assert result.returncode == 0, result.stderr
        assert "isolated-lnav-check" in result.stdout
