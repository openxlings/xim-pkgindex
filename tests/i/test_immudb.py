"""Tests for the immudb server package."""
import re
import shutil
import subprocess
from pathlib import Path

import pytest

from tests.lib.xpkg_parser import parse_xpkg
from tests.lib.assertions import (
    assert_required_fields,
    assert_valid_spec,
    assert_valid_type,
    assert_no_typos,
    assert_no_exec_xvm,
    assert_no_bashrc_modification,
    assert_no_direct_path_modification,
    assert_uses_new_api,
    assert_no_direct_pkg_manager,
    assert_xim_add_succeeds,
    assert_install_succeeds,
    assert_xvm_registered,
)
from tests.lib.platform_utils import skip_if_not, under_test, xlings_home

PKG = "immudb"
PKG_FILE = "pkgs/i/immudb.lua"
VERSION = "1.12.1"


def _run_lua(script, *args):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter is unavailable")
    return subprocess.run(
        [lua, "-", *args],
        input=script,
        text=True,
        capture_output=True,
        check=True,
    ).stdout


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_required_fields(self, meta):
        assert_required_fields(meta)

    @pytest.mark.static
    def test_valid_spec(self, meta):
        assert_valid_spec(meta)

    @pytest.mark.static
    def test_valid_type(self, meta):
        assert_valid_type(meta)

    @pytest.mark.static
    def test_no_typos(self):
        assert_no_typos(PKG_FILE)

    @pytest.mark.static
    def test_official_assets_and_hashes(self, meta):
        assert set(meta.platforms) == {"linux", "macosx", "windows"}
        assert meta.programs == ["immudb"]
        _run_lua(
            '''
import = function() end
dofile(arg[1])
assert(package.name == "immudb")
assert(package.description:find("server binary only", 1, true))
assert(package.licenses[1] == "BSL-1.1")
assert(package.xpm.linux.latest.ref == "1.12.1")
assert(package.xpm.macosx.latest.ref == "1.12.1")
assert(package.xpm.windows.latest.ref == "1.12.1")

local expected = {
    linux = { x86_64 = "amd64", aarch64 = "arm64" },
    macosx = { x86_64 = "amd64", aarch64 = "arm64" },
    windows = { x86_64 = "amd64" },
}
for platform, arches in pairs(expected) do
    local spec = package.xpm[platform]
    local version = assert(spec["1.12.1"])
    assert(spec.source:find("/v${version}/immudb-v${version}-", 1, true))
    for arch, alias in pairs(arches) do
        assert(version.arch_alias[arch] == alias)
        local digest = assert(version.sha256[arch], "missing hash: " .. platform .. "/" .. arch)
        assert(#digest == 64 and digest:match("^%x+$"))
    end
    for arch in pairs(version.sha256) do
        assert(arches[arch], "unsupported architecture declared: " .. platform .. "/" .. arch)
    end
end
assert(package.xpm.windows["1.12.1"].source == nil)
assert(package.extensions.autoupdate.resources.GLOBAL.required == true)
''',
            PKG_FILE,
        )

    @pytest.mark.static
    def test_hooks_install_only_the_server_binary(self):
        _run_lua(
            '''
import = function() end
local recipe = arg[1]
local function exercise(os_name, install_dir, source, expected)
    local files = {[source] = true}
    local moved, chmod, added, removed = nil, false, nil, nil
    fs = { mkdir_p = function(dir) assert(dir == install_dir) end }
    pkginfo = {
        install_file = function() return source end,
        install_dir = function() return install_dir end,
    }
    shell = { exec = function(args)
        assert(args[1] == "chmod" and args[2] == "+x")
        chmod = true
        return true
    end }
    xvm = {
        add = function(name, opts) added = {name, opts.bindir} end,
        remove = function(name) removed = name end,
    }
    os.getenv = function(name) if name == "OS" then return os_name end end
    os.isfile = function(path) return files[path] == true end
    os.tryrm = function(path) assert(path == install_dir) end
    os.mv = function(src, dst)
        assert(files[src], "source binary missing")
        files[src], files[dst], moved = nil, true, dst
    end
    dofile(recipe)
    assert(not installed(), "empty install dir counted as installed")
    assert(install())
    assert(moved == install_dir .. "/" .. expected)
    assert(installed(), "installed() must verify the binary")
    assert(chmod == (os_name ~= "Windows_NT"))
    assert(config())
    assert(added[1] == "immudb" and added[2] == install_dir)
    assert(uninstall())
    assert(removed == "immudb")
end

exercise(nil, "/tmp/immudb", "/cache/immudb-linux-amd64", "immudb")
exercise("Windows_NT", "C:/temp/immudb", "C:/cache/immudb-windows-amd64.exe", "immudb.exe")
''',
            PKG_FILE,
        )


class TestIndex:
    @pytest.mark.index
    def test_xim_add(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestIsolation:
    @pytest.mark.isolation
    def test_no_exec_xvm(self):
        assert_no_exec_xvm(PKG_FILE)

    @pytest.mark.isolation
    def test_no_bashrc(self):
        assert_no_bashrc_modification(PKG_FILE)

    @pytest.mark.isolation
    def test_no_path_modification(self):
        assert_no_direct_path_modification(PKG_FILE)

    @pytest.mark.isolation
    def test_new_api(self):
        assert_uses_new_api(PKG_FILE)

    @pytest.mark.isolation
    def test_no_direct_pkg_manager(self):
        assert_no_direct_pkg_manager(PKG_FILE)

    @pytest.mark.isolation
    def test_portable_lua_and_libxpkg_only(self):
        src = Path(PKG_FILE).read_text(encoding="utf-8")
        assert set(re.findall(r'import\("([^"]+)"\)', src)) <= {
            "xim.libxpkg.fs",
            "xim.libxpkg.pkginfo",
            "xim.libxpkg.xvm",
            "xim.pkgindex.shell",
        }
        assert not re.search(r'\b(?:path\.|is_host\(|os\.host\(|raise\()', src)


class TestLifecycle:
    @pytest.mark.lifecycle
    @skip_if_not("linux")
    def test_install(self):
        assert_install_succeeds(under_test(PKG, VERSION))


class TestVerify:
    def _run_immudb(self, *args):
        namespace = under_test(PKG, VERSION).split(":", 1)[0]
        binary = (
            Path(xlings_home()) / "data" / "xpkgs"
            / f"{namespace}-x-{PKG}" / VERSION / "immudb"
        )
        assert binary.is_file(), f"Missing installed payload binary: {binary}"
        work = Path(xlings_home()) / "immudb-version-help-work"
        assert not work.exists(), f"Refusing to reuse test directory: {work}"
        work.mkdir()
        try:
            result = subprocess.run(
                [str(binary), *args], cwd=work, capture_output=True,
                text=True, timeout=30
            )
            leftovers = list(work.iterdir())
        finally:
            shutil.rmtree(work)
        assert not leftovers, f"version/help created server data: {leftovers}"
        output = result.stdout + result.stderr
        assert result.returncode == 0, output
        return output

    @pytest.mark.verify
    @skip_if_not("linux")
    def test_version(self):
        assert VERSION in self._run_immudb("version")

    @pytest.mark.verify
    @skip_if_not("linux")
    def test_help(self):
        assert "service" in self._run_immudb("--help")

    @pytest.mark.verify
    @skip_if_not("linux")
    def test_xvm_registered(self):
        assert_xvm_registered("immudb")
