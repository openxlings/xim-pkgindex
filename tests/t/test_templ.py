"""templ's portable compiler: metadata, isolation, and offline generation."""
import os
from pathlib import Path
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
    assert_xim_add_succeeds,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xlings_client import XlingsClient
from tests.lib.xpkg_parser import parse_xpkg

PKG_FILE = "pkgs/t/templ.lua"
ROOT = Path(__file__).resolve().parents[2]
VERSION = "0.3.1118"


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_metadata(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_config_registers_package_name(meta)
        assert_no_typos(PKG_FILE)
        assert meta.name == "templ"
        assert meta.spec == "2"
        assert set(meta.platforms) == {"linux", "macosx", "windows"}

    @pytest.mark.static
    def test_complete_resource_matrix(self):
        lua = shutil.which("lua5.4") or shutil.which("lua")
        if not lua:
            pytest.skip("Lua interpreter not available")
        script = r'''
function import(_) end
dofile(arg[1])
local names = { linux = "Linux", macosx = "Darwin", windows = "Windows" }
for osname, upstream in pairs(names) do
    local platform = package.xpm[osname]
    local version = platform.latest.ref
    assert(version == "0.3.1118")
    local resource = platform[version]
    for _, arch in ipairs(package.archs) do
        local hash = resource.sha256[arch]
        assert(#hash == 64 and hash:match("^[0-9a-f]+$"))
        local filename = "templ_" .. upstream .. "_" .. resource.arch_alias[arch] .. ".tar.gz"
        local url = platform.source:gsub("%${version}", version)
            :gsub("%${arch_alias}", resource.arch_alias[arch])
        assert(url == "https://github.com/a-h/templ/releases/download/v" .. version .. "/" .. filename)
        local update = package.extensions.autoupdate.resources.GLOBAL.url[osname][arch]
        assert(update:gsub("%${tag}", "v" .. version) == url)
    end
end
'''
        result = subprocess.run(
            [lua, "-", str(ROOT / PKG_FILE)], input=script,
            capture_output=True, text=True, timeout=10,
        )
        assert result.returncode == 0, result.stdout + result.stderr


class TestIsolation:
    @pytest.mark.isolation
    def test_no_host_mutation(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)


class TestIndex:
    @pytest.mark.index
    def test_register(self):
        assert_xim_add_succeeds(PKG_FILE)


@pytest.fixture(scope="module")
def compiler():
    """Install again: CI's preceding archive test has already removed the package."""
    package = under_test("templ")
    ok, output = XlingsClient.install(package)
    assert ok, output
    base = Path(xlings_home()) / "subos"
    subos = os.environ.get("XLINGS_TEST_SUBOS")
    if not subos:
        subos = "current" if (base / "current").is_dir() else "default"
    shim = base / subos / "bin" / ("templ.exe" if os.name == "nt" else "templ")
    try:
        assert shim.is_file(), f"Missing package shim: {shim}\n{output}"
        yield str(shim)
    finally:
        ok, output = XlingsClient.remove(package)
        assert ok, output
        assert not os.path.lexists(shim), f"Uninstall left the shim behind: {shim}"


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_installed_payload(self, compiler):
        stores = Path(xlings_home()) / "data" / "xpkgs"
        payloads = list(stores.glob("*-x-templ/*"))
        exe = "templ.exe" if os.name == "nt" else "templ"
        assert any(all((p / f).is_file() for f in (exe, "LICENSE", "README.md"))
                   for p in payloads), f"Incomplete installed payload: {payloads}"


class TestVerify:
    @pytest.mark.verify
    def test_version(self, compiler):
        result = subprocess.run(
            [compiler, "version"], capture_output=True, text=True, timeout=15,
        )
        assert result.returncode == 0, result.stdout + result.stderr
        expected = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        assert expected in result.stdout + result.stderr

    @pytest.mark.verify
    def test_generate_offline(self, compiler, tmp_path):
        # A local module declaration keeps generation independent of network/module fetching.
        (tmp_path / "go.mod").write_text("module example.com/templ-smoke\n\ngo 1.23\n", encoding="utf-8")
        (tmp_path / "hello.templ").write_text(
            'package smoke\n\ntempl Hello(name string) {\n  <p>Hello, { name }!</p>\n}\n',
            encoding="utf-8",
        )
        env = dict(os.environ, GOPROXY="off", GOSUMDB="off", GOTOOLCHAIN="local")
        result = subprocess.run(
            [compiler, "generate", "-path", str(tmp_path)],
            cwd=tmp_path, env=env, capture_output=True, text=True, timeout=30,
        )
        assert result.returncode == 0, result.stdout + result.stderr
        generated = tmp_path / "hello_templ.go"
        assert generated.is_file(), result.stdout + result.stderr
        source = generated.read_text(encoding="utf-8")
        assert "package smoke" in source
        assert "func Hello(name string) templ.Component" in source
        assert "Hello, " in source
        assert '"github.com/a-h/templ"' in source
