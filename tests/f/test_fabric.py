"""Fabric recipe contracts and API-free command verification."""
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

PKG_FILE = "pkgs/f/fabric.lua"
VERSION = "1.4.588"
ROOT = Path(__file__).resolve().parents[2]


def _lua(script):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    assert lua, "Lua is required for recipe contract tests"
    result = subprocess.run(
        [lua, "-", PKG_FILE], input=script, text=True, capture_output=True,
        cwd=ROOT, timeout=20,
    )
    assert result.returncode == 0, result.stdout + result.stderr


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_metadata(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert meta.spec == "2"
        assert_valid_type(meta)
        assert_no_typos(PKG_FILE)
        assert_valid_xvm_node_kinds(meta)
        assert_config_registers_package_name(meta)
        assert set(meta.platforms) == {"linux", "macosx", "windows"}

    @pytest.mark.static
    def test_resource_matrix_and_autoupdate(self):
        _lua(r'''
import = function() end
assert(loadfile(arg[1]))()
assert(package.name == "fabric" and package.xvm_enable)
assert(#package.programs == 1 and package.programs[1] == "fabric")
assert(#package.archs == 2 and package.archs[1] == "x86_64" and package.archs[2] == "aarch64")
local au = assert(package.extensions.autoupdate)
assert(au.source == "https://github.com/danielmiessler/Fabric/releases")
assert(au.resources.CN == nil and au.resources.GLOBAL.required == true)
local platforms = {linux = "Linux", macosx = "Darwin", windows = "Windows"}
for platform, upstream in pairs(platforms) do
    local section = assert(package.xpm[platform])
    local version = section.latest.ref
    assert(section.deps == nil)
    local entry = assert(section[section.latest.ref])
    local count = 0
    for arch, hash in pairs(entry.sha256) do
        assert(arch == "x86_64" or arch == "aarch64")
        assert(#hash == 64 and hash:match("^[0-9a-f]+$"))
        local alias = arch == "aarch64" and "arm64" or "x86_64"
        assert(entry.arch_alias[arch] == alias)
        local ext = platform == "windows" and "zip" or "tar.gz"
        local expected = "https://github.com/danielmiessler/Fabric/releases/download/v" .. version .. "/fabric_"
            .. upstream .. "_" .. alias .. "." .. ext
        assert(section.source.GLOBAL:gsub("%${version}", version):gsub("%${arch_alias}", alias) == expected)
        assert(au.resources.GLOBAL.url[platform][arch]:gsub("%${tag}", "v" .. version) == expected)
        count = count + 1
    end
    assert(count == 2)
end
''')

    @pytest.mark.static
    def test_hooks_require_payload_and_route_only_fabric(self):
        _lua(r'''
import = function() end
winpath = assert(loadfile("libs/winpath.lua"))()
payload = assert(loadfile("libs/payload.lua"))()
assert(loadfile(arg[1]))()
local files, commands, adds, removes = {}, {}, {}, {}
local archive, dir = "/cache/fabric_Linux_x86_64.tar.gz", "/packages/fabric/1.4.585"
local exe = "fabric"
local docs = {"LICENSE", "README.md", "README.ar.md", "README.zh.md", "CHANGELOG.md"}
pkginfo = {
    name = function() return "fabric" end,
    install_file = function() return archive end,
    install_dir = function() return dir end,
}
os.isfile = function(p) return files[p] == true end
os.tryrm = function() files = {[archive] = true} end
os.host = function() return "windows" end -- used inside the shared zip extractor only
os.getenv = function(k) return k == "SystemRoot" and "C:\\Windows" or nil end
fs = {mkdir_p = function() end}
log = {info = function() end}
local extract = true
system = {exec = function(cmd)
    commands[#commands + 1] = cmd
    if extract then
        files[dir .. "/" .. exe] = true
        for _, doc in ipairs(docs) do files[dir .. "/" .. doc] = true end
    end
end}
xvm = {
    add = function(name, opts) adds[#adds + 1] = {name, opts} end,
    remove = function(name) removes[#removes + 1] = name end,
}
assert(not installed())
files[archive] = true
assert(install() and installed())
assert(commands[1] == 'tar -xzf "/cache/fabric_Linux_x86_64.tar.gz" -C "/packages/fabric/1.4.585"')
assert(commands[2] == 'chmod +x "/packages/fabric/1.4.585/fabric"')
for _, file in ipairs({exe, table.unpack(docs)}) do
    files[dir .. "/" .. file] = nil
    assert(not installed(), "missing " .. file .. " must invalidate installation")
    files[dir .. "/" .. file] = true
end
assert(config() and #adds == 1 and adds[1][1] == "fabric" and adds[1][2].bindir == dir)
assert(uninstall() and #removes == 1 and removes[1] == "fabric")
archive, dir, exe = "C:/cache/fabric_Windows_arm64.zip", "C:/packages/fabric/1.4.585", "fabric.exe"
commands = {}
files = {[archive] = true}
assert(install() and installed())
assert(#commands == 1)
assert(commands[1] == 'C:\\Windows\\System32\\tar.exe -xf "C:\\cache\\fabric_Windows_arm64.zip" -C "C:\\packages\\fabric\\1.4.585"')
extract = false
assert(not pcall(install), "empty extraction must fail closed")
files = {}
assert(not pcall(install), "missing archive must fail closed")
''')


class TestIsolation:
    @pytest.mark.isolation
    def test_subos_compliance(self):
        for check in (
            assert_no_exec_xvm, assert_no_bashrc_modification,
            assert_no_direct_path_modification, assert_uses_new_api,
            assert_no_direct_pkg_manager,
        ):
            check(PKG_FILE)
        source = (ROOT / PKG_FILE).read_text()
        assert set(re.findall(r'import\("([^"]+)"\)', source)) == {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.system",
            "xim.libxpkg.xvm", "xim.pkgindex.payload",
        }
        assert not re.search(r"\b(?:path\.|is_host\(|os\.host\(|raise\()", source)
        config = source.split("function config()", 1)[1].split("function uninstall()", 1)[0]
        assert "system.exec" not in config and "--setup" not in config


class TestIndex:
    @pytest.mark.index
    def test_register_recipe(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test("fabric"), timeout=180)


class TestVerify:
    @staticmethod
    def _binary():
        exe = "fabric.exe" if os.name == "nt" else "fabric"
        base = Path(xlings_home()) / "subos"
        for subos in (os.environ.get("XLINGS_TEST_SUBOS", "default"), "current"):
            binary = base / subos / "bin" / exe
            if binary.exists():
                return str(binary)
        pytest.fail("installed Fabric shim was not found")

    def _run(self, tmp_path, *args, input=None):
        home = tmp_path / "home"
        home.mkdir(exist_ok=True)
        env = dict(os.environ, HOME=str(home), USERPROFILE=str(home), XDG_CONFIG_HOME=str(home / ".config"))
        result = subprocess.run(
            [self._binary(), *args], input=input, text=True, capture_output=True,
            env=env, cwd=tmp_path, timeout=30,
        )
        assert result.returncode == 0, result.stdout + result.stderr
        return result.stdout + result.stderr, home

    @pytest.mark.verify
    def test_help_and_version_without_setup(self, tmp_path):
        version, home = self._run(tmp_path, "--version")
        assert version.strip() == VERSION
        help_text, _ = self._run(tmp_path, "--help")
        assert "--pattern=" in help_text and "--print-prompt" in help_text
        # Upstream creates empty data/cache directories, but not settings or keys.
        assert not [p for p in home.rglob("*") if p.is_file()], "help/version must not write user settings"

    @pytest.mark.verify
    def test_local_prompt_without_api_key(self, tmp_path):
        # Upstream requires an .env file for non-help commands, even offline ones.
        # Supply only an empty file in a throwaway HOME; never run --setup.
        config = tmp_path / "home" / ".config" / "fabric"
        config.mkdir(parents=True)
        dotenv = config / ".env"
        dotenv.write_text("")
        output, _ = self._run(tmp_path, "--print-prompt", input="Fabric offline prompt sentinel")
        assert "User:" in output and "Fabric offline prompt sentinel" in output
        assert dotenv.read_text() == ""
