"""Official choose binaries, installed without changing host configuration."""
import os
from pathlib import Path
import platform
import re
import shutil
import subprocess
import sys

import pytest

from tests.lib.assertions import (
    assert_config_registers_package_name,
    assert_install_succeeds,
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

PKG = "choose"
PKG_FILE = "pkgs/c/choose.lua"
ROOT = Path(__file__).resolve().parents[2]
VERSION = "1.3.7"
HASHES = {
    "linux/x86_64": "f9958b15b9c5e2ed21162dcd21e514b51a03efc8dcbf730546c3dbef8a2eba2a",
    "macosx/aarch64": "ba89bf6b9bc180e452699cd33e324407f03c9e081f7894f34b4d17fba1ea74d6",
    "windows/x86_64": "9233beade020c3e74854911a15aa973f7dc9f4253abe8856b8c273579a555903",
}
SUPPORTED = pytest.mark.skipif(
    (sys.platform, platform.machine().lower()) not in {
        ("linux", "x86_64"), ("darwin", "arm64"), ("darwin", "aarch64"),
        ("win32", "amd64"), ("win32", "x86_64"),
    },
    reason="No indexed upstream binary for this platform/architecture",
)


def _lua(script, *args):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter is unavailable")
    result = subprocess.run(
        [lua, "-", str(ROOT / PKG_FILE), *args], input=script,
        cwd=ROOT, capture_output=True, text=True, timeout=15,
    )
    assert result.returncode == 0, result.stdout + result.stderr
    return result.stdout


def _shim():
    suffix = ".exe" if os.name == "nt" else ""
    names = [os.environ["XLINGS_TEST_SUBOS"]] if os.environ.get("XLINGS_TEST_SUBOS") else ["current", "default"]
    for name in names:
        candidate = Path(xlings_home()) / "subos" / name / "bin" / (PKG + suffix)
        if candidate.is_file():
            return candidate
    pytest.fail("Installed choose shim is missing")


class TestStatic:
    @pytest.mark.static
    def test_metadata(self):
        meta = parse_xpkg(PKG_FILE)
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)
        assert_no_typos(PKG_FILE)
        assert meta.spec == "2" and meta.name == PKG

    @pytest.mark.static
    def test_verified_matrix_and_update_templates(self):
        output = _lua(r'''
function import() end
dofile(arg[1])
assert(table.concat(package.archs, ",") == "x86_64,aarch64")
assert(package.licenses[1] == "GPL-3.0-or-later")
assert(package.xvm_enable and package.programs[1] == "choose")
local auto = package.extensions.autoupdate
assert(auto.source == "https://github.com/theryangeary/choose/releases")
assert(auto.resources.GLOBAL.required and not auto.resources.CN)
local expected = {
    linux = { x86_64 = "choose-x86_64-unknown-linux-musl" },
    macosx = { aarch64 = "choose-aarch64-apple-darwin" },
    windows = { x86_64 = "choose-x86_64-pc-windows-gnu.exe" },
}
for plat, arches in pairs(expected) do
    local p = assert(package.xpm[plat])
    assert(p.latest.ref == "1.3.7" and not p.deps)
    local hashes = p["1.3.7"].sha256
    for arch in pairs(hashes) do assert(arches[arch], "unexpected architecture") end
    for arch, asset in pairs(arches) do
        local url = "https://github.com/theryangeary/choose/releases/download/v1.3.7/" .. asset
        assert(p.source:gsub("%${version}", "1.3.7") == url)
        assert(auto.resources.GLOBAL.url[plat][arch]:gsub("%${tag}", "v1.3.7") == url)
        print(plat .. "/" .. arch .. " " .. assert(hashes[arch]))
    end
end
''')
        assert dict(line.split() for line in output.splitlines()) == HASHES

    @pytest.mark.static
    @pytest.mark.parametrize("windows", [False, True])
    def test_hooks_and_missing_payload(self, windows):
        _lua(r'''
function import() end
dofile(arg[1])
local windows = arg[2] == "windows"
local binary = windows and "choose.exe" or "choose"
local archive = windows and "C:\\cache\\choose-x86_64-pc-windows-gnu.exe" or "/cache/choose-x86_64-unknown-linux-musl"
local dir, present, moved, chmod, added, removed = "/isolated/choose", false, false, false, false, false
pkginfo = { install_file = function() return archive end, install_dir = function() return dir end }
fs = { mkdir_p = function(p) assert(p == dir) end }
os.tryrm = function(p) assert(p == dir) end
os.mv = function(src, dst)
    assert(src == archive and dst == dir .. "/" .. binary)
    moved = true
    present = true
end
os.isfile = function(p) assert(p == dir .. "/" .. binary); return present end
system = { exec = function(cmd)
    assert(not windows and cmd == 'chmod +x "/isolated/choose/choose"')
    chmod = true
end }
xvm = {
    add = function(name, opts) assert(name == "choose" and opts.bindir == dir); added = true end,
    remove = function(name) assert(name == "choose"); removed = true end,
}
assert(not installed())
assert(install() and installed() and moved and chmod == not windows)
assert(config() and added)
assert(uninstall() and removed)
present = false
os.mv = function() end
local ok, err = pcall(install)
assert(not ok and tostring(err):find("choose: missing executable:", 1, true))
''', "windows" if windows else "unix")


class TestIsolation:
    @pytest.mark.isolation
    def test_subos_only(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        source = (ROOT / PKG_FILE).read_text(encoding="utf-8")
        assert set(re.findall(r'import\("([^"]+)"\)', source)) <= {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo",
            "xim.libxpkg.system", "xim.libxpkg.xvm",
        }
        assert not re.search(r'\b(?:path\.|is_host\(|os\.host\(|raise\()', source)


class TestIndex:
    @pytest.mark.index
    def test_registration(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    @SUPPORTED
    def test_install(self):
        assert_install_succeeds(under_test(PKG))


class TestVerify:
    @pytest.mark.verify
    @SUPPORTED
    def test_version(self):
        result = subprocess.run(
            [str(_shim()), "--version"], capture_output=True, text=True, timeout=15,
        )
        assert result.returncode == 0, result.stdout + result.stderr
        assert result.stdout.strip() == "choose " + VERSION

    @pytest.mark.verify
    @SUPPORTED
    def test_select_column(self):
        result = subprocess.run(
            [str(_shim()), "1"], input="one two three\na b c\n",
            capture_output=True, text=True, timeout=15,
        )
        assert result.returncode == 0, result.stdout + result.stderr
        assert result.stdout == "two\nb\n"
