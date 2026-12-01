"""NextTrace raw-binary contracts and offline CLI smoke tests (never trace)."""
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
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG_FILE = "pkgs/n/nexttrace.lua"
ROOT = Path(__file__).resolve().parents[2]
VERSION = "1.7.6"


def run_lua(script, *args):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter unavailable")
    return subprocess.run(
        [lua, "-", str(ROOT / PKG_FILE), str(ROOT / "libs/payload.lua"), *args],
        input=script, text=True, capture_output=True, check=True, timeout=10,
    ).stdout


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_metadata(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_no_typos(PKG_FILE)
        assert_valid_xvm_node_kinds(meta)
        assert_config_registers_package_name(meta)
        assert meta.spec == "2"
        assert meta.programs == ["nexttrace"]
        assert meta.has_installed and meta.has_install and meta.has_config and meta.has_uninstall
        assert set(meta.platforms) == {"linux", "macosx", "windows"}

    @pytest.mark.static
    def test_resources_and_autoupdate(self):
        run_lua('''
import = function() end
dofile(arg[1])
assert(package.xvm_enable)
assert(#package.archs == 2)
local au = package.extensions.autoupdate
assert(au.source == "https://github.com/nxtrace/NTrace-core/releases")
assert(au.resources.CN == nil)
assert(au.resources.GLOBAL.required == true)
local seen = {}
for _, platform in ipairs({ "linux", "macosx", "windows" }) do
    local p = assert(package.xpm[platform])
    assert(p.latest.ref == "''' + VERSION + '''")
    local v = p[p.latest.ref]
    local count = 0
    for arch, hash in pairs(v.sha256) do
        assert(arch == "x86_64" or arch == "aarch64")
        assert(#hash == 64 and hash:match("^%x+$") and not seen[hash])
        seen[hash] = true
        local url = p.source:gsub("%${version}", p.latest.ref):gsub("%${arch_alias}", v.arch_alias[arch])
        local auto = au.resources.GLOBAL.url[platform][arch]:gsub("%${tag}", "v" .. p.latest.ref)
        assert(url == auto)
        assert(not url:find("nexttrace-tiny", 1, true))
        assert((url:match("%.exe$") ~= nil) == (platform == "windows"))
        count = count + 1
    end
    assert(count == 2)
end
''')

    @pytest.mark.static
    @pytest.mark.parametrize("asset,executable", [
        ("nexttrace_linux_amd64", "nexttrace"),
        ("nexttrace_darwin_arm64", "nexttrace"),
        ("nexttrace_windows_amd64.exe", "nexttrace.exe"),
        ("nexttrace_windows_arm64.exe", "nexttrace.exe"),
    ])
    def test_install_and_missing_payload(self, asset, executable):
        run_lua('''
import = function() end
payload = dofile(arg[2])
dofile(arg[1])
local source, name = arg[3], arg[4]
local target = "/isolated/nexttrace/" .. name
local files, commands = {}, {}
pkginfo = {
    install_file = function() return source end,
    install_dir = function() return "/isolated/nexttrace" end,
    name = function() return "nexttrace" end,
}
fs = { mkdir_p = function(dir) assert(dir == "/isolated/nexttrace") end }
os.isfile = function(path) return files[path] == true end
os.mv = function(src, dst)
    assert(src == source and dst == target)
    files[dst] = true
end
system = { exec = function(command) table.insert(commands, command) end }
log = { error = function() end }
assert(not installed())
assert(install())
assert(installed())
if name:match("%.exe$") then assert(#commands == 0)
else assert(#commands == 1 and commands[1] == 'chmod +x "' .. target .. '"') end
files[target] = nil
assert(not installed())
os.mv = function() end
local ok, err = pcall(install)
assert(not ok and tostring(err):find(name, 1, true))
local added, removed
xvm = {
    add = function(name, opt) added = name; assert(opt.bindir == "/isolated/nexttrace") end,
    remove = function(name) removed = name end,
}
assert(config() and uninstall())
assert(added == "nexttrace" and removed == added)
''', asset, executable)


class TestIsolation:
    @pytest.mark.isolation
    def test_isolation(self):
        for check in (assert_no_exec_xvm, assert_no_bashrc_modification,
                      assert_no_direct_path_modification, assert_no_direct_pkg_manager,
                      assert_uses_new_api):
            check(PKG_FILE)
        source = (ROOT / PKG_FILE).read_text()
        assert set(re.findall(r'import\("([^"]+)"\)', source)) == {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.system",
            "xim.libxpkg.xvm", "xim.pkgindex.payload",
        }
        assert not re.search(r"\b(?:path\.|os\.host\(|os\.arch\(|raise\(|try\s*\{)", source)
        assert not re.search(r"\b(?:sudo|setcap|chown)\b|chmod\s+[2467][0-7]{3}", source)


class TestIndex:
    @pytest.mark.index
    def test_register(self, tmp_path, monkeypatch):
        monkeypatch.setenv("XLINGS_HOME", str(tmp_path / "xlings"))
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test("nexttrace"), timeout=180)


class TestVerify:
    @pytest.mark.verify
    @pytest.mark.parametrize("flag,expected", [
        ("--version", "NextTrace v" + os.environ.get("XLINGS_TEST_VERSION", VERSION)),
        ("--help", "--max-hops"),
    ])
    def test_offline_cli(self, flag, expected):
        suffix = ".exe" if os.name == "nt" else ""
        subos = Path(xlings_home()) / "subos"
        candidates = [subos / name / "bin" / ("nexttrace" + suffix)
                      for name in ("current", "default")]
        candidates.extend(subos.glob("*/bin/nexttrace" + suffix))
        shim = next((p for p in candidates if p.is_file()), None)
        assert shim is not None, f"No nexttrace shim under {subos}"
        result = subprocess.run([str(shim), flag], capture_output=True, text=True, timeout=15)
        assert result.returncode == 0, result.stdout + result.stderr
        output = re.sub(r"\x1b\[[0-9;]*m", "", result.stdout + result.stderr)
        assert expected in output
