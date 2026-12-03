"""Tests for the Microsoft Edit package."""
import os
from pathlib import Path
import re
import shutil
import subprocess

import pytest

from tests.lib.xpkg_parser import parse_xpkg
from tests.lib.assertions import (
    assert_required_fields, assert_valid_spec, assert_valid_type,
    assert_no_typos, assert_no_exec_xvm, assert_no_bashrc_modification,
    assert_no_direct_path_modification, assert_uses_new_api,
    assert_no_direct_pkg_manager, assert_xim_add_succeeds,
    assert_install_succeeds, assert_command_output, assert_xvm_registered,
)
from tests.lib.platform_utils import skip_if_not, xlings_home

PKG = "edit"
PKG_FILE = "pkgs/e/edit.lua"
VERSION = "2.0.0"


def _run_lua(script, *args):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter is unavailable")
    return subprocess.run(
        [lua, "-", *args], input=script, text=True, capture_output=True, check=True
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
    def test_release_assets_and_autoupdate_matrix(self):
        """Pin only assets published in Microsoft's v2.0.0 release."""
        _run_lua('''
import = function() end
dofile(arg[1])
local ver = arg[2]
local expected = {
    linux = {
        x86_64 = {
            url = "https://github.com/microsoft/edit/releases/download/v2.0.0/edit-2.0.0-x86_64-linux-gnu.tar.gz",
            sha256 = "7854d477e73e7b94cd02f35959eea778a4d8408f6ffc657644ae1a715124786c",
            template = "https://github.com/microsoft/edit/releases/download/v${version}/edit-${version}-x86_64-linux-gnu.tar.gz",
        },
        aarch64 = {
            url = "https://github.com/microsoft/edit/releases/download/v2.0.0/edit-2.0.0-aarch64-linux-gnu.tar.gz",
            sha256 = "b39f0b128d29d4c00f32a416c515f2c7758e0ec8d7457ee10b948e7b76636da4",
            template = "https://github.com/microsoft/edit/releases/download/v${version}/edit-${version}-aarch64-linux-gnu.tar.gz",
        },
    },
    macosx = {
        aarch64 = {
            url = "https://github.com/microsoft/edit/releases/download/v2.0.0/edit-2.0.0-aarch64-apple-darwin.tar.gz",
            sha256 = "00093500243fa0cda3f3e90f3798943db22f09f9c4ec457360964aa337ca192c",
            template = "https://github.com/microsoft/edit/releases/download/v${version}/edit-${version}-aarch64-apple-darwin.tar.gz",
        },
    },
    windows = {
        x86_64 = {
            url = "https://github.com/microsoft/edit/releases/download/v2.0.0/edit-2.0.0-x86_64-windows.zip",
            sha256 = "97b8f2c667faea8f211af5f9c879602949164911d74d16f540bbe31ad46c14cb",
            template = "https://github.com/microsoft/edit/releases/download/v${version}/edit-${version}-x86_64-windows.zip",
        },
        aarch64 = {
            url = "https://github.com/microsoft/edit/releases/download/v2.0.0/edit-2.0.0-aarch64-windows.zip",
            sha256 = "074012a4fa080391407d4e9963d3463cd24da007729f915490362e48061d2488",
            template = "https://github.com/microsoft/edit/releases/download/v${version}/edit-${version}-aarch64-windows.zip",
        },
    },
}
assert(package.spec == "2" and package.xvm_enable == true)
assert(package.programs and package.programs[1] == "edit")
assert(package.extensions.autoupdate.source == "https://github.com/microsoft/edit/releases")
local global = assert(package.extensions.autoupdate.resources.GLOBAL)
assert(global.required == true)
for platform, arches in pairs(expected) do
    local matrix = assert(package.xpm[platform], "missing platform " .. platform)
    assert(matrix.latest and matrix.latest.ref == ver)
    local release = assert(matrix[ver])
    local templates = assert(global.url[platform])
    for arch, resource in pairs(arches) do
        local entry = assert(release[arch], "missing " .. platform .. "/" .. arch)
        assert(entry.url == resource.url)
        assert(entry.sha256 == resource.sha256)
        assert(#entry.sha256 == 64 and entry.sha256:match("^%x+$"))
        assert(templates[arch] == resource.template)
    end
    for arch in pairs(release) do
        assert(arches[arch], "unsupported release asset " .. platform .. "/" .. arch)
    end
    for arch in pairs(templates) do
        assert(arches[arch], "unsupported autoupdate asset " .. platform .. "/" .. arch)
    end
end
assert(package.xpm.macosx[ver].x86_64 == nil, "no official macOS x86_64 asset")
''', PKG_FILE, VERSION)

    @pytest.mark.static
    def test_install_config_and_uninstall_hooks(self):
        _run_lua('''
import = function() end
dofile(arg[1])
local present, moved, added, removed = {}, {}, {}, {}
present["/tmp/cache/edit"] = true
pkginfo = {
    install_dir = function() return "/opt/xpkgs/edit/2.0.0" end,
    install_file = function() return "/tmp/cache/edit-2.0.0-x86_64-linux-gnu.tar.gz" end,
}
os.getenv = function() return nil end
os.isfile = function(path) return present[path] == true end
os.tryrm = function() end
fs = { mkdir_p = function() end }
os.mv = function(src, dst)
    table.insert(moved, {src, dst})
    present[src] = nil
    present[dst] = true
end
payload = { unpack = function() error("unexpected archive extraction on Linux") end }
xvm = {
    add = function(name, opts) table.insert(added, {name, opts}) end,
    remove = function(name) table.insert(removed, name) end,
}
assert(not installed())
assert(install())
assert(#moved == 1 and moved[1][1] == "/tmp/cache/edit")
assert(moved[1][2] == "/opt/xpkgs/edit/2.0.0/edit")
assert(installed())
assert(config())
assert(#added == 1 and added[1][1] == "edit")
assert(added[1][2].bindir == "/opt/xpkgs/edit/2.0.0")
assert(uninstall())
assert(#removed == 1 and removed[1] == "edit")
''', PKG_FILE)

    @pytest.mark.static
    def test_windows_zip_extraction_hook(self):
        _run_lua('''
import = function() end
dofile(arg[1])
local present, unpack_calls = {}, {}
pkginfo = {
    install_dir = function() return "C:/xpkgs/edit/2.0.0" end,
    install_file = function() return "C:/cache/edit-2.0.0-x86_64-windows.zip" end,
}
os.getenv = function(key)
    if key == "OS" then return "Windows_NT" end
    return nil
end
os.isfile = function(path) return present[path] == true end
os.tryrm = function() end
fs = { mkdir_p = function() end }
payload = {
    unpack = function(opts)
        table.insert(unpack_calls, opts)
        assert(opts.strip == 1 and opts.extracted == nil)
        present["C:/xpkgs/edit/2.0.0/edit.exe"] = true
    end,
}
xvm = { add = function() end, remove = function() end }
assert(not installed())
assert(install())
assert(installed())
assert(#unpack_calls == 1)
''', PKG_FILE)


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
            "xim.pkgindex.payload",
        }
        assert not re.search(r'\b(?:path\.|is_host\(|os\.host\(|raise\()', src)


class TestLifecycle:
    @pytest.mark.lifecycle
    @skip_if_not("linux")
    def test_install(self):
        assert_install_succeeds(PKG)


class TestVerify:
    @pytest.mark.verify
    @skip_if_not("linux")
    def test_edit_version(self):
        assert_command_output("edit --version", contains=VERSION)

    @pytest.mark.verify
    @skip_if_not("linux")
    def test_xvm_edit(self):
        assert_xvm_registered("edit")

    @pytest.mark.verify
    @skip_if_not("linux")
    def test_edit_shim_exists_in_test_subos(self):
        subos = os.environ.get("XLINGS_TEST_SUBOS", "current")
        shim = Path(xlings_home()) / "subos" / subos / "bin" / "edit"
        assert shim.is_file(), f"xvm shim not found: {shim}"
