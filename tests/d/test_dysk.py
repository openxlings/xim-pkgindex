"""Recipe, isolation and runtime tests for the dysk filesystem utility."""
import json
import os
from pathlib import Path
import re
import shutil
import subprocess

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
    assert_xvm_registered,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "dysk"
PKG_FILE = "pkgs/d/dysk.lua"
VERSION = "3.8.2"
RESOURCES = {
    ("linux", "x86_64"): ("x86_64-unknown-linux-musl.tar.gz", "c049d9cf17ad06fcf9f1d4cf0cfca9f7d04aceaf0d800f0c300c058aa81390a3"),
    ("linux", "aarch64"): ("aarch64-unknown-linux-musl.tar.gz", "1017a880c83cd37d9794c1ab2b02937b21dce2bd0684965cf7e787c7b6593b31"),
    ("macosx", "x86_64"): ("x86_64-apple-darwin.tar.gz", "a43276096cdcffa1c997bfb4c1784c0a3eb0b7b1ded82c1bebb0d65181bfbeaa"),
    ("macosx", "aarch64"): ("aarch64-apple-darwin.tar.gz", "0f28f093614fd9b48ab0a053768bc3b6551421cfa6cb06c3cd90db2c82ce2380"),
    ("windows", "x86_64"): ("x86_64-pc-windows-gnu.zip", "4ad33528a87d7127546f8d84ec07a12d1d6b5109286bc168ddbad2646ca3a73e"),
}


def _run_lua(script, *args):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter is not installed")
    return subprocess.run(
        [lua, "-", PKG_FILE, *args], input=script, capture_output=True,
        text=True, check=True, timeout=15,
    ).stdout


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


@pytest.mark.static
class TestStatic:
    def test_metadata(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_valid_xvm_node_kinds(meta)
        assert_config_registers_package_name(meta)
        assert_no_typos(PKG_FILE)
        assert meta.spec == "2"
        assert meta.name == PKG
        assert meta.programs == [PKG]
        assert set(meta.platforms) == {"linux", "macosx", "windows"}

    def test_resource_matrix(self):
        output = _run_lua('''
import = function() end
dofile(arg[1])
assert(package.xvm_enable and package.ci.mirror)
assert(#package.archs == 2 and package.archs[1] == "x86_64" and package.archs[2] == "aarch64")
local auto = package.extensions.autoupdate
assert(auto.source == "https://github.com/Canop/dysk/releases")
assert(auto.resources.GLOBAL.required and not auto.resources.CN)
for plat, section in pairs(package.xpm) do
    local version = section.latest.ref
    assert(version == "3.8.2")
    assert(not section.deps, "self-contained upstream binaries need no dependencies")
    for arch, hash in pairs(section[version].sha256) do
        local url = section.source:gsub("%${version}", version):gsub("%${arch}", arch)
        local template = assert(auto.resources.GLOBAL.url[plat][arch])
        local update_url = template:gsub("%${tag}", "v" .. version):gsub("%${version}", version)
        assert(url == update_url, "autoupdate resource differs from install resource")
        print(plat .. "\\t" .. arch .. "\\t" .. hash .. "\\t" .. url)
    end
end
''')
        actual = {}
        for line in output.splitlines():
            platform, arch, digest, url = line.split("\t")
            actual[platform, arch] = (url, digest)
        expected = {
            key: (f"https://github.com/Canop/dysk/releases/download/v{VERSION}/dysk-v{VERSION}-{asset}", digest)
            for key, (asset, digest) in RESOURCES.items()
        }
        assert actual == expected

    @pytest.mark.parametrize("resource", list(RESOURCES.values()))
    def test_archive_landing_and_completeness(self, resource):
        asset, _ = resource
        _run_lua(r'''
import = function() end
winpath = assert(loadfile("libs/winpath.lua"))()
payload = assert(loadfile("libs/payload.lua"))()
dofile(arg[1])
local filename = "dysk-v3.8.2-" .. arg[2]
local stem = filename:gsub("%.tar%.gz$", ""):gsub("%.zip$", "")
local is_windows = filename:match("%.zip$") ~= nil
local root = "/installed/dysk/3.8.2"
local files, dirs, additions, removals = {}, { ["/cache/" .. stem] = true }, {}, {}
local required = {
    is_windows and "dysk.exe" or "dysk", "LICENSE", "README.md", "CHANGELOG.md",
    "man/dysk.1", "completion/dysk.bash", "completion/dysk.fish",
    "completion/dysk.elv", "completion/_dysk",
}
pkginfo = {
    name = function() return "dysk" end,
    install_file = function() return "/cache/" .. filename end,
    install_dir = function() return root end,
}
os.isfile = function(p) return files[p] == true end
os.isdir = function(p) return dirs[p] == true end
os.tryrm = function(p) dirs[p] = nil end
os.mv = function(src, dst)
    assert(src == "/cache/" .. stem and dst == root)
    dirs[src], dirs[dst] = nil, true
    for _, rel in ipairs(required) do files[dst .. "/" .. rel] = true end
end
fs = { mkdir_p = function(p) dirs[p] = true end }
log = { info = function() end }
xvm = {
    add = function(name, options) additions[#additions + 1] = {name, options} end,
    remove = function(name) removals[#removals + 1] = name end,
}
assert(not installed())
assert(install())
assert(installed())
for _, rel in ipairs(required) do
    files[root .. "/" .. rel] = nil
    assert(not installed(), "accepted missing " .. rel)
    files[root .. "/" .. rel] = true
end
assert(config() and #additions == 1)
assert(additions[1][1] == "dysk" and additions[1][2].bindir == root)
assert(uninstall() and #removals == 1 and removals[1] == "dysk")
os.mv = function() files[root .. "/LICENSE"] = nil end
dirs["/cache/" .. stem] = true
local ok, err = pcall(install)
assert(not ok and tostring(err):find("LICENSE", 1, true), "missing payload was accepted")
''', asset)

    def test_windows_zip_fallback(self):
        _run_lua(r'''
import = function() end
winpath = assert(loadfile("libs/winpath.lua"))()
payload = assert(loadfile("libs/payload.lua"))()
dofile(arg[1])
local root = "C:/installed/dysk/3.8.2"
local archive = "C:\\cache\\dysk-v3.8.2-x86_64-pc-windows-gnu.zip"
pkginfo = {
    name = function() return "dysk" end,
    install_file = function() return archive end,
    install_dir = function() return root end,
}
os.host = function() return "windows" end
os.getenv = function(key) return key == "SystemRoot" and "C:\\Windows" or nil end
os.isdir = function() return false end
os.tryrm = function() end
fs = { mkdir_p = function() end }
log = { info = function() end }
local commands = {}
system = { exec = function(command) commands[#commands + 1] = command end }
-- payload.require reads every expected output after extraction, even for ZIPs.
local checked = {}
os.isfile = function(path) checked[#checked + 1] = path; return true end
assert(install())
assert(#commands == 1)
assert(commands[1] == 'C:\\Windows\\System32\\tar.exe -xf "C:\\cache\\dysk-v3.8.2-x86_64-pc-windows-gnu.zip" --strip-components=1 -C "C:\\installed\\dysk\\3.8.2"')
assert(#checked == 9 and checked[1] == root .. "/dysk.exe")
''')

    def test_empty_install_file_rejected(self):
        _run_lua('''
import = function() end
dofile(arg[1])
pkginfo = { install_file = function() return "" end }
local ok, err = pcall(install)
assert(not ok and tostring(err):find("install_file is empty", 1, true))
''')


@pytest.mark.isolation
class TestIsolation:
    @pytest.mark.parametrize("check", [
        assert_no_exec_xvm, assert_no_bashrc_modification,
        assert_no_direct_path_modification, assert_uses_new_api,
        assert_no_direct_pkg_manager,
    ])
    def test_isolation(self, check):
        check(PKG_FILE)

    def test_portable_api_boundary(self):
        source = Path(PKG_FILE).read_text(encoding="utf-8")
        assert set(re.findall(r'import\("([^"]+)"\)', source)) == {
            "xim.libxpkg.pkginfo", "xim.libxpkg.xvm", "xim.pkgindex.payload",
        }
        assert not re.search(r'\b(?:path\.|os\.host\(|is_host\(|raise\(|try\s*\{)', source)


class TestIndex:
    @pytest.mark.index
    def test_registration(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test(PKG), timeout=120)


@pytest.mark.verify
class TestVerify:
    def _run(self, *args):
        suffix = ".exe" if os.name == "nt" else ""
        root = Path(xlings_home()) / "subos"
        subos = os.environ.get("XLINGS_TEST_SUBOS", "current")
        bindir = root / subos / "bin"
        if not bindir.is_dir():
            bindir = root / "default" / "bin"
        shim = bindir / (PKG + suffix)
        assert shim.is_file(), f"Missing installed shim: {shim}"
        result = subprocess.run([str(shim), *args], capture_output=True, text=True, timeout=30)
        assert result.returncode == 0, result.stdout + result.stderr
        return result.stdout

    def test_version(self):
        expected = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        assert expected in self._run("--version")

    def test_xvm_registered(self):
        assert_xvm_registered(PKG)

    def test_json_filesystems(self):
        filesystems = json.loads(self._run("--json", "--all", "--remote-stats", "no"))
        assert isinstance(filesystems, list)
        assert filesystems, "No filesystems were reported"
        assert all(isinstance(filesystem, dict) for filesystem in filesystems)
