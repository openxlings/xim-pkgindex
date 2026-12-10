"""Git Town official archives, Git dependency, isolated routing, and offline CLI."""
import os
from pathlib import Path
import re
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

PKG = "git-town"
PKG_FILE = "pkgs/g/git-town.lua"
ROOT = Path(__file__).resolve().parents[2]


def run_lua(source):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    assert lua, "Lua is required for recipe contract tests"
    result = subprocess.run([lua, "-", str(ROOT / PKG_FILE)], input=source,
                            cwd=ROOT, text=True, capture_output=True, timeout=15)
    assert result.returncode == 0, result.stdout + result.stderr
    return result


def run_xlings(*args):
    binary = shutil.which("xlings")
    assert binary, "xlings is required"
    result = subprocess.run([binary, *args, "--agent"], text=True,
                            capture_output=True, timeout=180)
    output = result.stdout + result.stderr
    assert result.returncode == 0, output
    assert "[error]" not in output.lower(), output
    return output


def executable(name=PKG):
    suffix = ".exe" if os.name == "nt" else ""
    for subos in ("current", "default"):
        candidate = Path(xlings_home()) / "subos" / subos / "bin" / (name + suffix)
        if candidate.is_file():
            return candidate
    pytest.fail(f"Missing installed {name} shim")


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_metadata(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)
        assert_no_typos(PKG_FILE)
        assert meta.spec == "2"
        assert meta.programs == [PKG]
        assert set(meta.platforms) == {"linux", "windows"}

    @pytest.mark.static
    def test_resources_and_dependency(self):
        run_lua('''
import = function() end
dofile(arg[1])
local expected = {
    linux = {
        x86_64 = {"intel", "32ed5e9a7d96784c1aede35bc233c2fcd548e36042688a938278f7b5aa49851c"},
        aarch64 = {"arm", "635633fb9bdc7d761803de39a27f3c7ae99597b4e40618dec4f3b1c9b81ac423"},
    },
    windows = {
        x86_64 = {"intel", "583ea41342fb109a9d4a860b74f0a48e40e1dff5feb1ada722b6453a48338bd9"},
    },
}
assert(package.xvm_enable)
local auto = package.extensions.autoupdate
assert(auto.source == "https://github.com/git-town/git-town/releases")
assert(auto.resources.CN == nil)
for platform, arches in pairs(expected) do
    local section = assert(package.xpm[platform])
    assert(section.latest.ref == "24.2.0")
    assert(#section.deps.runtime == 1 and section.deps.runtime[1] == "xim:git")
    local version = section["24.2.0"]
    for arch, data in pairs(arches) do
        assert(version.sha256[arch] == data[2])
        assert(version.arch_alias[arch] == data[1])
        local url = section.source.GLOBAL:gsub("${version}", "24.2.0"):gsub("${arch_alias}", data[1])
        local cn = section.source.CN:gsub("${version}", "24.2.0"):gsub("${arch_alias}", data[1])
        assert(cn == "https://gitcode.com/xlings-res/git-town/releases/download/24.2.0/"
            .. url:match("([^/]+)$"))
        assert(auto.resources.GLOBAL.url[platform][arch]:gsub("${tag}", "v24.2.0") == url)
    end
    for arch in pairs(version.sha256) do assert(arches[arch]) end
    for arch in pairs(auto.resources.GLOBAL.url[platform]) do assert(arches[arch]) end
end
assert(package.xpm.macosx == nil)
assert(auto.resources.GLOBAL.url.macosx == nil)
''')

    @pytest.mark.static
    @pytest.mark.parametrize("windows", [False, True])
    def test_archive_hooks(self, windows):
        run_lua(r'''
import = function() end
payload = dofile("libs/payload.lua")
winpath = dofile("libs/winpath.lua")
dofile(arg[1])
local windows = WINDOWS
local root = windows and "C:/packages/git-town" or "/packages/git-town"
local archive = windows and "C:/cache/git-town_windows_intel_64.zip" or "/cache/git-town_linux_intel_64.tar.gz"
local exe = windows and "git-town.exe" or "git-town"
local files, commands = {[archive] = true}, {}
local missing = false
pkginfo = {name = function() return "git-town" end,
           install_file = function() return archive end,
           install_dir = function() return root end}
os.host = function() return windows and "windows" or "linux" end
os.getenv = function() return "C:\\Windows" end
os.isfile = function(p) return files[p] == true end
os.tryrm = function() files = {[archive] = true} end
fs = {mkdir_p = function() end}
log = {info = function() end}
system = {exec = function(command)
    table.insert(commands, command)
    if command:find("tar", 1, true) then
        for _, f in ipairs({exe, "LICENSE", "README.md", "CHANGELOG.md"}) do
            if not missing or f ~= exe then files[root .. "/" .. f] = true end
        end
    end
end}
local added, removed
xvm = {add = function(name, options) added = {name, options} end,
       remove = function(name) removed = name end}
assert(not installed())
assert(install() and installed())
if windows then
    assert(#commands == 1)
    assert(commands[1]:find("System32\\tar.exe", 1, true))
else
    assert(#commands == 2)
    assert(commands[1] == 'tar -xzf "' .. archive .. '" -C "' .. root .. '"')
    assert(commands[2] == 'chmod +x "' .. root .. '/git-town"')
end
for _, f in ipairs({exe, "LICENSE", "README.md", "CHANGELOG.md"}) do
    files[root .. "/" .. f] = nil
    assert(not installed(), "missing payload was accepted: " .. f)
    files[root .. "/" .. f] = true
end
assert(config() and added[1] == "git-town" and added[2].bindir == root)
assert(uninstall() and removed == "git-town")
missing = true
local ok, err = pcall(install)
assert(not ok and tostring(err):find(exe, 1, true), "missing executable must fail installation")
'''.replace("WINDOWS", str(windows).lower()))


class TestIsolation:
    @pytest.mark.isolation
    def test_subos_only(self, meta):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        assert all(i.startswith("xim.libxpkg.") or i == "xim.pkgindex.payload"
                   for i in meta.imports)
        assert not re.search(r"\b(?:path\.|os\.host\(|is_host\(|raise\(|try\s*\{)", meta.raw_content)
        assert "git config" not in meta.raw_content
        assert "git clone" not in meta.raw_content
        assert "io.writefile" not in meta.raw_content


class TestIndex:
    @pytest.mark.index
    def test_register_and_search(self):
        run_xlings("config", "--add-xpkg", str(ROOT / PKG_FILE))
        assert PKG in run_xlings("search", under_test(PKG))


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        run_xlings("install", under_test(PKG), "-y")
        assert executable().is_file()
        assert executable("git").is_file()


class TestVerify:
    @pytest.mark.verify
    def test_offline_help_version(self, tmp_path):
        env = dict(os.environ, HOME=str(tmp_path), USERPROFILE=str(tmp_path),
                   GIT_CONFIG_NOSYSTEM="1", GIT_CONFIG_GLOBAL=os.devnull)
        git = executable("git")
        subprocess.run([str(git), "init", str(tmp_path / "repo")],
                       env=env, capture_output=True, check=True, timeout=15)
        config = tmp_path / "repo" / ".git" / "config"
        before = config.read_bytes()
        for args, expected in [( ["--version"], "Git Town 24.2.0"),
                               (["help", "sync"], "sync")]:
            result = subprocess.run([str(executable()), *args],
                                    cwd=tmp_path / "repo", env=env, text=True,
                                    capture_output=True, check=True, timeout=15)
            assert expected in result.stdout + result.stderr
        assert config.read_bytes() == before
        assert not (tmp_path / ".gitconfig").exists()
