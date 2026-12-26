"""Static, isolation, index, and lifecycle checks for mold."""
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
    assert_valid_xvm_node_kinds,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "mold"
PKG_FILE = "pkgs/m/mold.lua"
ROOT = Path(__file__).resolve().parents[2]


def _lua(script):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter unavailable")
    subprocess.run(
        [lua, "-", PKG_FILE], input=script, text=True,
        capture_output=True, check=True, cwd=ROOT, timeout=10,
    )


def _xlings(*args):
    name = "xlings.exe" if os.name == "nt" else "xlings"
    native = Path(xlings_home()) / "bin" / name
    executable = str(native) if native.is_file() else shutil.which(name)
    assert executable, f"Native {name} executable unavailable"
    result = subprocess.run(
        [executable, *args], capture_output=True, text=True, timeout=180,
        cwd=ROOT, env=os.environ.copy(),
    )
    assert result.returncode == 0, result.stdout + result.stderr


class TestStatic:
    @pytest.mark.static
    @pytest.mark.parametrize("check", [
        assert_required_fields,
        assert_valid_spec,
        assert_valid_type,
        assert_valid_xvm_node_kinds,
        assert_config_registers_package_name,
    ])
    def test_metadata(self, check):
        check(parse_xpkg(PKG_FILE))

    @pytest.mark.static
    def test_no_typos(self):
        assert_no_typos(PKG_FILE)

    @pytest.mark.static
    def test_matrix_deps_and_updater_urls(self):
        _lua('''
import = function() end
dofile(arg[1])
assert(package.spec == "2" and package.name == "mold")
assert(package.licenses[1] == "MIT" and package.xvm_enable)
assert(package.programs[1] == "mold" and package.programs[2] == "ld.mold")

local linux = assert(package.xpm.linux)
assert(linux.latest.ref == "3.1.0")
local deps = linux.deps.runtime
assert(deps[1] == "xim:glibc@>=2.39" and deps[2] == "xim:gcc-runtime@15.1.0")

local au = package.extensions.autoupdate
assert(au.source == "https://github.com/rui314/mold/releases")
assert(au.resources.GLOBAL.required == true and au.resources.CN == nil)

local expected = {
    linux = {
        x86_64 = "https://github.com/rui314/mold/releases/download/v3.1.0/mold-3.1.0-x86_64-linux.tar.gz",
        aarch64 = "https://github.com/rui314/mold/releases/download/v3.1.0/mold-3.1.0-aarch64-linux.tar.gz",
    },
    macosx = {
        aarch64 = "https://github.com/rui314/mold/releases/download/v3.1.0/mold-3.1.0-arm64-macos.tar.gz",
    },
}
for platform, arches in pairs(expected) do
    local p = assert(package.xpm[platform])
    assert(p.latest.ref == "3.1.0")
    local entry = assert(p["3.1.0"])
    for arch, expected_url in pairs(arches) do
        local sha = assert(entry.sha256[arch])
        assert(#sha == 64 and sha:match("^%x+$"))
        local update = au.resources.GLOBAL.url[platform][arch]
            :gsub("%${tag}", "v3.1.0")
            :gsub("%${version}", "3.1.0")
        assert(update == expected_url, platform .. "/" .. arch)
    end
end
assert(package.xpm.macosx["3.1.0"].sha256.x86_64 == nil)
assert(package.xpm.windows == nil)
''')

    @pytest.mark.static
    def test_hooks(self):
        _lua('''
import = function() end
dofile(arg[1])
local files, adds, removes = {}, {}, {}
local archive = "/cache/mold-3.1.0-x86_64-linux.tar.gz"
local extracted = "/cache/mold-3.1.0-x86_64-linux"
local dir = "/packages/mold/3.1.0"
string.replace = function(s, old, new)
    return (s:gsub(old:gsub("%.", "%%."), new))
end
pkginfo = {
    install_file = function() return archive end,
    install_dir = function() return dir end,
}
os.isfile = function(p) return files[p] == true end
os.tryrm = function(p)
    for k in pairs(files) do
        if k == p or k:sub(1, #p + 1) == p .. "/" then files[k] = nil end
    end
end
os.mv = function(src, dst)
    local moved = {}
    for k, v in pairs(files) do
        if k:sub(1, #src + 1) == src .. "/" then
            moved[dst .. k:sub(#src + 1)] = v
            files[k] = nil
        end
    end
    for k, v in pairs(moved) do files[k] = v end
end
xvm = {
    add = function(name, opt) adds[#adds + 1] = {name, opt.bindir} end,
    remove = function(name) removes[#removes + 1] = name end,
}

assert(not installed())
files[extracted .. "/bin/mold"] = true
files[extracted .. "/bin/ld.mold"] = true
assert(install() and installed())
assert(config() and #adds == 2)
assert(adds[1][1] == "mold" and adds[1][2] == dir .. "/bin")
assert(adds[2][1] == "ld.mold" and adds[2][2] == dir .. "/bin")
assert(uninstall() and #removes == 2)
assert(removes[1] == "mold" and removes[2] == "ld.mold")

files = {[extracted .. "/bin/mold"] = true}
local ok, err = pcall(install)
assert(not ok and err:find("ld.mold", 1, true))
''')


class TestIsolation:
    @pytest.mark.isolation
    @pytest.mark.parametrize("check", [
        assert_no_exec_xvm,
        assert_no_bashrc_modification,
        assert_no_direct_path_modification,
        assert_uses_new_api,
        assert_no_direct_pkg_manager,
    ])
    def test_isolation(self, check):
        check(PKG_FILE)


class TestIndex:
    @pytest.mark.index
    def test_register(self):
        _xlings("config", "--add-xpkg", str(ROOT / PKG_FILE))


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        _xlings("install", under_test(PKG), "-y")


class TestVerify:
    @pytest.mark.verify
    def test_version(self):
        expected = os.environ.get("XLINGS_TEST_VERSION", "3.1.0")
        exe = Path(xlings_home()) / "subos" / "current" / "bin" / "mold"
        result = subprocess.run([str(exe), "--version"], capture_output=True, text=True, timeout=10)
        assert result.returncode == 0
        assert f"mold {expected}" in result.stdout
