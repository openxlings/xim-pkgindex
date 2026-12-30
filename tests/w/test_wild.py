"""Static, isolation, index, and lifecycle checks for wild."""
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
from tests.lib.platform_utils import xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "wild"
PKG_FILE = "pkgs/w/wild.lua"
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
    def test_matrix_and_updater_urls(self):
        _lua('''
import = function() end
dofile(arg[1])
assert(package.spec == "2" and package.name == "wild")
assert(package.namespace == "wild-linker")
assert(package.licenses[1] == "Apache-2.0" and package.licenses[2] == "MIT")
assert(package.xvm_enable)
assert(#package.programs == 1 and package.programs[1] == "wild")
assert(package.xpm.macosx == nil and package.xpm.windows == nil)

local linux = assert(package.xpm.linux)
assert(linux.latest.ref == "0.11.0")
assert(linux.deps == nil, "static-pie musl payload declares no runtime deps")

local au = package.extensions.autoupdate
assert(au.source == "https://github.com/wild-linker/wild/releases")
assert(au.resources.GLOBAL.required == true and au.resources.CN == nil)

local expected = {
    x86_64 = "https://github.com/wild-linker/wild/releases/download/0.11.0/wild-linker-0.11.0-x86_64-unknown-linux-musl.tar.gz",
    aarch64 = "https://github.com/wild-linker/wild/releases/download/0.11.0/wild-linker-0.11.0-aarch64-unknown-linux-musl.tar.gz",
}
local entry = assert(linux["0.11.0"])
for arch, expected_url in pairs(expected) do
    local sha = assert(entry.sha256[arch])
    assert(#sha == 64 and sha:match("^%x+$"))
    local url = linux.source
        :gsub("%${version}", "0.11.0")
        :gsub("%${arch_alias}", entry.arch_alias[arch])
    local update = au.resources.GLOBAL.url.linux[arch]
        :gsub("%${tag}", "0.11.0")
        :gsub("%${version}", "0.11.0")
    assert(url == expected_url and update == expected_url, arch)
end
''')

    @pytest.mark.static
    def test_hooks(self):
        _lua('''
import = function() end
dofile(arg[1])
local files, adds, removes = {}, {}, {}
local archive = "/cache/wild-linker-0.11.0-x86_64-unknown-linux-musl.tar.gz"
local extracted = "/cache/wild-linker-0.11.0-x86_64-unknown-linux-musl"
local dir = "/packages/wild/0.11.0"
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
files[extracted .. "/wild"] = true
assert(install() and installed())
assert(config() and #adds == 1)
assert(adds[1][1] == "wild" and adds[1][2] == dir)
assert(uninstall() and #removes == 1 and removes[1] == "wild")

files = {}
local ok, err = pcall(install)
assert(not ok and err:find("wild binary", 1, true))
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
        _xlings("install", f"wild-linker:{PKG}", "-y")


class TestVerify:
    @pytest.mark.verify
    def test_version(self):
        expected = os.environ.get("XLINGS_TEST_VERSION", "0.11.0")
        exe = Path(xlings_home()) / "subos" / "current" / "bin" / "wild"
        result = subprocess.run([str(exe), "--version"], capture_output=True, text=True, timeout=10)
        assert result.returncode == 0
        assert f"Wild {expected}" in result.stdout
