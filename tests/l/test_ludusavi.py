"""Tests for the Ludusavi package."""
from pathlib import Path
import re
import shutil
import subprocess

import pytest

from tests.lib.assertions import (
    assert_command_output,
    assert_config_registers_package_name,
    assert_install_succeeds,
    assert_no_bashrc_modification,
    assert_no_direct_path_modification,
    assert_no_direct_pkg_manager,
    assert_no_exec_xvm,
    assert_no_typos,
    assert_platform_supported,
    assert_required_fields,
    assert_uses_new_api,
    assert_valid_spec,
    assert_valid_type,
    assert_valid_xvm_node_kinds,
    assert_xim_add_succeeds,
    assert_xvm_registered,
)
from tests.lib.platform_utils import skip_if_not, under_test
from tests.lib.xpkg_parser import parse_xpkg

PKG = "ludusavi"
PKG_FILE = "pkgs/l/ludusavi.lua"
RELEASE_VERSION = "0.31.0"
REPO = Path(__file__).resolve().parents[2]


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
        cwd=REPO,
    ).stdout


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_required_fields(self, meta):
        assert_required_fields(meta)

    @pytest.mark.static
    def test_valid_spec_and_type(self, meta):
        assert_valid_spec(meta)
        assert meta.spec == "2"
        assert_valid_type(meta)

    @pytest.mark.static
    def test_no_typos(self):
        assert_no_typos(PKG_FILE)

    @pytest.mark.static
    def test_xvm_registration_metadata(self, meta):
        assert_valid_xvm_node_kinds(meta)
        assert_config_registers_package_name(meta)
        assert meta.programs == ["ludusavi"]
        for platform in ("linux", "macosx", "windows"):
            assert_platform_supported(meta, platform)

    @pytest.mark.static
    def test_release_matrix_digests_and_update_resources(self):
        _run_lua(
            r''' 
import = function() end
assert(loadfile(arg[1]))()
assert(package.name == "ludusavi")
assert(package.extensions.autoupdate.source == "https://github.com/mtkennerly/ludusavi/releases")
assert(package.xpm.linux.deps[1] == "xim:gtk3")
assert(#package.archs == 2 and package.archs[1] == "x86_64" and package.archs[2] == "aarch64")

local version = "0.31.0"
local expected = {
    linux = {
        arch = "x86_64",
        url = "https://github.com/mtkennerly/ludusavi/releases/download/v0.31.0/ludusavi-v0.31.0-linux.tar.gz",
        sha256 = "7322ff45d41eae7ae064a80d8c9ecccc5b8fb6fc090a603a66369cd4b054068d",
        template = "https://github.com/mtkennerly/ludusavi/releases/download/${tag}/ludusavi-${tag}-linux.tar.gz",
    },
    macosx = {
        arch = "aarch64",
        url = "https://github.com/mtkennerly/ludusavi/releases/download/v0.31.0/ludusavi-v0.31.0-mac.tar.gz",
        sha256 = "5787e64d4c795180ab485535cae0b0ef6ee14d4fbe3813797a86913a37cc47f1",
        template = "https://github.com/mtkennerly/ludusavi/releases/download/${tag}/ludusavi-${tag}-mac.tar.gz",
    },
    windows = {
        arch = "x86_64",
        url = "https://github.com/mtkennerly/ludusavi/releases/download/v0.31.0/ludusavi-v0.31.0-win64.zip",
        sha256 = "f47a8ad8c708f01d2eb124704973beffab205e292f5287a10fc4a101f8d68706",
        template = "https://github.com/mtkennerly/ludusavi/releases/download/${tag}/ludusavi-${tag}-win64.zip",
    },
}

local resources = package.extensions.autoupdate.resources.GLOBAL
assert(resources.required == true)
local count = 0
for platform, expected_entry in pairs(expected) do
    count = count + 1
    local p = assert(package.xpm[platform], "missing platform " .. platform)
    assert(p.latest and p.latest.ref == version, "wrong latest ref on " .. platform)
    assert(p.deps == nil or platform == "linux", "unexpected dependency declaration")
    local entry = assert(p[version], "missing version " .. platform)
    local asset = assert(entry[expected_entry.arch], "missing architecture " .. platform)
    assert(asset.url == expected_entry.url, "wrong upstream URL " .. platform)
    assert(asset.sha256 == expected_entry.sha256, "wrong upstream digest " .. platform)
    assert(#asset.sha256 == 64 and asset.sha256:match("^%x+$"))
    assert(resources.url[platform][expected_entry.arch] == expected_entry.template)
    local arches = 0
    for arch in pairs(entry) do
        arches = arches + 1
        assert(arch == expected_entry.arch, "unverified architecture " .. platform .. "/" .. arch)
    end
    assert(arches == 1)
end
assert(count == 3)
assert(package.xpm.macosx.deps == nil and package.xpm.windows.deps == nil)
''',
            PKG_FILE,
        )

    @pytest.mark.static
    def test_install_hooks_handle_flat_posix_archives_and_windows_zip(self):
        _run_lua(
            r''' 
import = function() end
assert(loadfile(arg[1]))()

local dir = "/xpkgs/ludusavi/0.31.0"
local archive = "/cache/ludusavi-v0.31.0-linux.tar.gz"
local files, commands, adds, removes = {}, {}, {}, {}
local make_output = true
local unpack_calls = 0
pkginfo = {
    install_file = function() return archive end,
    install_dir = function() return dir end,
}
fs = { mkdir_p = function(path) assert(path == dir) end }
os.tryrm = function(path)
    for name in pairs(files) do
        if name:sub(1, #path + 1) == path .. "/" then files[name] = nil end
    end
end
payload = {
    present = function(names)
        assert(#names == 1)
        return files[dir .. "/" .. names[1]] == true
    end,
    require = function(names)
        assert(#names == 1)
        assert(files[dir .. "/" .. names[1]], "install left out " .. names[1])
    end,
    unpack = function(options)
        unpack_calls = unpack_calls + 1
        assert(type(options) == "table" and next(options) == nil)
        if make_output then files[dir .. "/ludusavi.exe"] = true end
    end,
}
shell = {
    exec = function(args)
        commands[#commands + 1] = args
        if args[1] == "tar" and make_output then files[dir .. "/ludusavi"] = true end
    end,
}
xvm = {
    add = function(name, options) adds[#adds + 1] = { name, options } end,
    remove = function(name) removes[#removes + 1] = name end,
}

assert(not installed())
assert(install())
assert(installed())
assert(#commands == 2)
assert(commands[1][1] == "tar" and commands[1][2] == "-xzf")
assert(commands[1][3] == archive and commands[1][4] == "-C" and commands[1][5] == dir)
assert(commands[2][1] == "chmod" and commands[2][2] == "+x")
assert(commands[2][3] == dir .. "/ludusavi")
assert(config())
assert(#adds == 1 and adds[1][1] == "ludusavi" and adds[1][2].bindir == dir)
assert(uninstall() and #removes == 1 and removes[1] == "ludusavi")

files = {}
make_output = false
assert(not pcall(install), "install must fail when the archive yields no executable")

commands = {}
archive = "C:/cache/ludusavi-v0.31.0-win64.zip"
make_output = true
assert(not installed())
assert(install())
assert(installed())
assert(unpack_calls == 1)
assert(#commands == 0, "Windows zip must use payload.unpack, not the POSIX tar branch")
assert(config())
assert(#adds == 2 and adds[2][1] == "ludusavi" and adds[2][2].bindir == dir)
assert(uninstall() and #removes == 2 and removes[2] == "ludusavi")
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
        src = (REPO / PKG_FILE).read_text(encoding="utf-8")
        assert set(re.findall(r'import\("([^"]+)"\)', src)) <= {
            "xim.libxpkg.fs",
            "xim.libxpkg.pkginfo",
            "xim.libxpkg.xvm",
            "xim.pkgindex.payload",
            "xim.pkgindex.shell",
        }
        assert not re.search(r"\b(?:path\.|is_host\(|os\.host\(|raise\()", src)


class TestLifecycle:
    @pytest.mark.lifecycle
    @skip_if_not("linux")
    def test_install(self):
        assert_install_succeeds(under_test(PKG, RELEASE_VERSION), timeout=300)


class TestVerify:
    @pytest.mark.verify
    @skip_if_not("linux")
    def test_version(self):
        assert_command_output("ludusavi --version", contains=f"ludusavi {RELEASE_VERSION}")

    @pytest.mark.verify
    @skip_if_not("linux")
    def test_xvm_registered(self):
        assert_xvm_registered("ludusavi")
