"""zrok: official v2 CLI payload and account-free offline verification."""
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys

import pytest

from tests.lib.assertions import (
    assert_config_registers_package_name, assert_install_succeeds,
    assert_no_bashrc_modification, assert_no_direct_path_modification,
    assert_no_direct_pkg_manager, assert_no_exec_xvm, assert_no_typos,
    assert_required_fields, assert_uses_new_api, assert_valid_spec,
    assert_valid_type, assert_valid_xvm_node_kinds, assert_xim_add_succeeds,
    assert_xvm_registered,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "zrok"
VERSION = "2.0.11"
PKG_FILE = "pkgs/z/zrok.lua"
ROOT = Path(__file__).resolve().parents[2]


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


def _payload():
    namespace = under_test(PKG).split(":")[0]
    version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
    return Path(xlings_home()) / "data" / "xpkgs" / f"{namespace}-x-zrok" / version


def _shim(name):
    for subos in (os.environ.get("XLINGS_TEST_SUBOS", "current"), "default"):
        path = Path(xlings_home()) / "subos" / subos / "bin" / name
        for candidate in (path, path.with_suffix(".exe")):
            if candidate.is_file():
                return str(candidate)
    pytest.fail(f"missing xvm shim: {name}")


class TestStatic:
    @pytest.mark.static
    def test_metadata(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert meta.spec == "2"
        assert_valid_type(meta)
        assert_no_typos(PKG_FILE)
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)

    @pytest.mark.static
    def test_resources(self):
        lua = shutil.which("lua5.4") or shutil.which("lua")
        assert lua, "Lua is required to verify the resource matrix"
        script = r'''
function import() end
dofile(arg[1])
assert(package.name == "zrok")
assert(package.licenses[1] == "Apache-2.0")
local arches = {linux = {"x86_64", "aarch64"}, macosx = {"x86_64", "aarch64"}, windows = {"x86_64"}}
for platform, names in pairs(arches) do
    local p = package.xpm[platform]
    assert(p.latest.ref == "2.0.11")
    assert(p.source:find("https://github.com/openziti/zrok/releases/download/", 1, true) == 1)
    local count = 0
    for arch, hash in pairs(p["2.0.11"].sha256) do
        count = count + 1
        assert(#hash == 64 and hash:match("^[0-9a-f]+$"))
        assert(p["2.0.11"].arch_alias[arch])
    end
    assert(count == #names)
    for _, arch in ipairs(names) do assert(p["2.0.11"].sha256[arch]) end
end
assert(package.xpm.linux.deps.runtime[1] == "xim:glibc@>=2.44.3")
'''
        subprocess.run([lua, "-", PKG_FILE], input=script, text=True,
                       capture_output=True, check=True, cwd=ROOT)

    @pytest.mark.static
    def test_hook_payload_contract(self):
        lua = shutil.which("lua5.4") or shutil.which("lua")
        assert lua
        script = r'''
function import() end
dofile(arg[1])
local seen = {}
payload = {present = function(files)
    for _, file in ipairs(files) do
        if not seen[file] then return false end
    end
    return true
end}
assert(not installed())
seen = {zrok2 = true, LICENSE = true, ["README.md"] = true, ["CHANGELOG.md"] = true}
assert(installed())
seen.LICENSE = nil
assert(not installed())
seen.zrok2 = nil; seen["zrok2.exe"] = true; seen.LICENSE = true
assert(installed())
local added, removed = {}, {}
pkginfo = {install_dir = function() return "/pkg" end, version = function() return "2.0.11" end}
os.isfile = function() return false end
xvm = {add = function(name, opt) added[name] = opt end, remove = function(name) removed[name] = true end}
assert(config())
assert(added.zrok.alias == "zrok2" and added.zrok2.alias == "zrok2")
assert(added.zrok2.binding == "zrok@2.0.11")
assert(uninstall())
assert(removed.zrok and removed.zrok2)
'''
        subprocess.run([lua, "-", PKG_FILE], input=script, text=True,
                       capture_output=True, check=True, cwd=ROOT)


class TestIsolation:
    @pytest.mark.isolation
    def test_isolation(self):
        for check in (assert_no_exec_xvm, assert_no_bashrc_modification,
                      assert_no_direct_path_modification, assert_no_direct_pkg_manager,
                      assert_uses_new_api):
            check(PKG_FILE)
        src = (ROOT / PKG_FILE).read_text()
        assert not re.search(r'\b(?:path\.|is_host\(|os\.host\(|raise\()', src)
        imports = re.findall(r'import\("([^"]+)"\)', src)
        assert all(module.startswith("xim.libxpkg.") or module in {
            "xim.pkgindex.payload", "xim.pkgindex.shell"} for module in imports)


class TestIndex:
    @pytest.mark.index
    def test_register(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test(PKG, os.environ.get("XLINGS_TEST_VERSION", VERSION)))


class TestVerify:
    @pytest.mark.verify
    def test_payload_and_registration(self):
        directory = _payload()
        exe = "zrok2.exe" if os.name == "nt" else "zrok2"
        for name in (exe, "LICENSE", "README.md", "CHANGELOG.md"):
            assert (directory / name).is_file(), name
        assert "Apache License" in (directory / "LICENSE").read_text()
        assert_xvm_registered("zrok")
        assert_xvm_registered("zrok2")

    @pytest.mark.verify
    def test_offline_commands(self, tmp_path):
        env = dict(os.environ, HOME=str(tmp_path), USERPROFILE=str(tmp_path),
                   XDG_CONFIG_HOME=str(tmp_path / "config"))
        for name in ("zrok", "zrok2"):
            exe = _shim(name)
            for args, expected in ((["version"], os.environ.get("XLINGS_TEST_VERSION", VERSION)),
                                   (["--help"], "Create backend access for shares"),
                                   (["status"], "To create a local environment")):
                result = subprocess.run([exe, *args], capture_output=True, text=True,
                                        timeout=20, env=env)
                assert result.returncode == 0, result.stdout + result.stderr
                assert expected in result.stdout + result.stderr
        assert not list(tmp_path.rglob("*")), "offline commands must not create an enabled environment"

    @pytest.mark.verify
    @pytest.mark.skipif(not sys.platform.startswith("linux"), reason="ELF verification")
    def test_managed_loader(self):
        result = subprocess.run(["readelf", "-l", str(_payload() / "zrok2")],
                                capture_output=True, text=True, check=True)
        loader = re.search(r"Requesting program interpreter: (.+?)\]", result.stdout)
        assert loader, result.stdout
        path = Path(loader[1])
        assert path.is_file()
        home = Path(xlings_home()).resolve()
        assert path.resolve().is_relative_to(home)
        listing = subprocess.run([str(path), "--list", str(_payload() / "zrok2")],
                                 capture_output=True, text=True, check=True)
        libraries = re.findall(r"=> (/\S+)", listing.stdout)
        assert libraries, listing.stdout
        assert all(Path(lib).resolve().is_relative_to(home) for lib in libraries), listing.stdout
