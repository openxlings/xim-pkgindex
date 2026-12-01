"""ghq metadata, isolated lifecycle hooks, and offline local-repository use."""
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

PKG = "ghq"
PKG_FILE = "pkgs/g/ghq.lua"
VERSION = "1.12.0"
REPO = Path(__file__).resolve().parents[2]


def _lua(script, *args):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter is unavailable")
    return subprocess.run(
        [lua, "-", PKG_FILE, *args], input=script, text=True,
        capture_output=True, check=True, cwd=REPO,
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
        assert_valid_xvm_node_kinds(meta)
        assert_config_registers_package_name(meta)
        assert_no_typos(PKG_FILE)
        assert meta.spec == "2"
        assert meta.programs == [PKG]
        assert set(meta.platforms) == {"linux", "windows"}
        assert set(meta.imports) == {
            "xim.libxpkg.pkginfo", "xim.libxpkg.system", "xim.libxpkg.xvm",
            "xim.pkgindex.payload",
        }

    @pytest.mark.static
    def test_supported_release_resources_and_git_dependency(self):
        _lua(r'''
import = function() end
dofile(arg[1])
assert(package.licenses[1] == "MIT" and #package.licenses == 1)
assert(#package.archs == 1 and package.archs[1] == "x86_64")
assert(package.programs[1] == "ghq" and #package.programs == 1)
assert(package.xpm.source == "https://github.com/x-motemen/ghq/releases/download/v${version}/ghq_${os}_${arch_alias}.zip")
local expected = {
    linux = "160e4430014f67eceea4aa899e9dcd8c09e3944d90902ed96fd6cac916f8aad6",
    windows = "1525c69728ced46ccf7ed364c8daf7ea12b25b3ee63881e6da0e8584c8ca3159",
}
for platform, digest in pairs(expected) do
    local section = assert(package.xpm[platform])
    assert(section.latest.ref == "1.12.0")
    assert(section.deps.runtime[1] == "xim:git" and #section.deps.runtime == 1)
    local entry = assert(section[section.latest.ref])
    assert(entry.arch_alias.x86_64 == "amd64")
    assert(entry.sha256.x86_64 == digest)
    assert(#entry.sha256.x86_64 == 64 and entry.sha256.x86_64:match("^[0-9a-f]+$"))
end
assert(package.xpm.macosx == nil)
local au = package.extensions.autoupdate
assert(au.source == package.repo .. "/releases")
assert(au.resources.GLOBAL.url.linux.x86_64:match("/ghq_linux_amd64%.zip$"))
assert(au.resources.GLOBAL.url.windows.x86_64:match("/ghq_windows_amd64%.zip$"))
''')

    @pytest.mark.static
    @pytest.mark.parametrize("platform", ["linux", "windows"])
    def test_hooks_assert_payload_and_unregister(self, platform):
        _lua(r'''
import = function() end
local platform = arg[2]
local windows = platform == "windows"
local archive = "/isolated/cache/ghq_" .. platform .. "_amd64.zip"
local dir = "/isolated/xpkgs/ghq/1.12.0"
local exe = windows and "ghq.exe" or "ghq"
local names = {exe, "LICENSE", "CREDITS", "README.adoc", "CHANGELOG.md"}
local files = {[archive] = true}
local unpacked, commands, adds, removes = {}, {}, {}, {}
pkginfo = {
    install_file = function() return archive end,
    install_dir = function() return dir end,
}
os.isfile = function(path) return files[path] == true end
payload = {
    present = function(required)
        for _, name in ipairs(required) do
            if not files[dir .. "/" .. name] then return false end
        end
        return true
    end,
    unpack = function(options)
        unpacked = options
        for _, name in ipairs(names) do files[dir .. "/" .. name] = true end
        return true
    end,
    require = function(required)
        for _, name in ipairs(required) do
            assert(files[dir .. "/" .. name], "missing " .. name)
        end
        return true
    end,
}
system = {exec = function(command) commands[#commands + 1] = command end}
xvm = {
    add = function(name, options) adds[#adds + 1] = {name, options} end,
    remove = function(name) removes[#removes + 1] = name end,
}
dofile(arg[1])
assert(not installed())
assert(install())
assert(unpacked.extracted == "ghq_" .. platform .. "_amd64")
assert(unpacked.strip == 1)
assert(installed())
if windows then
    assert(#commands == 0)
else
    assert(#commands == 1 and commands[1]:find("chmod +x", 1, true))
end
assert(config())
assert(#adds == 1 and adds[1][1] == "ghq" and adds[1][2].bindir == dir)
assert(uninstall())
assert(#removes == 1 and removes[1] == "ghq")
for _, name in ipairs(names) do
    files[dir .. "/" .. name] = nil
    assert(not installed(), "installed() must reject missing " .. name)
    files[dir .. "/" .. name] = true
end
files[archive] = nil
local ok, err = pcall(install)
assert(not ok and tostring(err):find(archive, 1, true), "missing archive must fail")
''', platform)


class TestIsolation:
    @pytest.mark.isolation
    def test_isolation_contract(self, meta):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        assert set(meta.imports) <= {
            "xim.libxpkg.pkginfo", "xim.libxpkg.system", "xim.libxpkg.xvm",
            "xim.pkgindex.payload",
        }
        assert not re.search(r"\b(?:path\.|is_host\(|os\.host\(|raise\()", meta.raw_content)


class TestIndex:
    @pytest.mark.index
    def test_add(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test(PKG), timeout=120)


class TestVerify:
    def _shim(self, name):
        suffix = ".exe" if os.name == "nt" else ""
        subos = os.environ.get("XLINGS_TEST_SUBOS", "current")
        shim = Path(xlings_home()) / "subos" / subos / "bin" / (name + suffix)
        assert shim.is_file(), f"Missing isolated shim: {shim}"
        return shim

    @pytest.mark.verify
    def test_version(self):
        result = subprocess.run(
            [str(self._shim(PKG)), "--version"], text=True, capture_output=True,
            check=True, timeout=15,
        )
        assert VERSION in result.stdout

    @pytest.mark.verify
    def test_discovers_local_repository_without_global_git_config(self, tmp_path):
        ghq = self._shim(PKG)
        git = self._shim("git")
        ghq_root = tmp_path / "ghq-root"
        repo = ghq_root / "github.com" / "example" / "offline-fixture"
        repo.mkdir(parents=True)
        home = tmp_path / "home"
        home.mkdir()
        gitconfig = home / "gitconfig"
        original_config = b"[user]\n\tname = Offline Fixture\n\temail = offline@example.invalid\n"
        gitconfig.write_bytes(original_config)
        env = os.environ.copy()
        env.update({
            "GHQ_ROOT": str(ghq_root),
            "HOME": str(home),
            "USERPROFILE": str(home),
            "GIT_CONFIG_GLOBAL": str(gitconfig),
            "GIT_CONFIG_NOSYSTEM": "1",
            "XDG_CONFIG_HOME": str(home / ".config"),
            "GIT_ALLOW_PROTOCOL": "file",
            "PATH": str(git.parent) + os.pathsep + env.get("PATH", ""),
        })

        subprocess.run(
            [str(git), "init", "--quiet", str(repo)], env=env,
            capture_output=True, check=True, timeout=30,
        )
        root = subprocess.run(
            [str(ghq), "root"], env=env, text=True, capture_output=True,
            check=True, timeout=15,
        ).stdout.strip()
        listed = subprocess.run(
            [str(ghq), "list", "--full-path"], env=env, text=True,
            capture_output=True, check=True, timeout=15,
        ).stdout.splitlines()
        assert Path(root) == ghq_root
        assert str(repo) in listed
        assert gitconfig.read_bytes() == original_config
        assert not (home / ".gitconfig").exists()
        assert not (home / ".config" / "git" / "config").exists()
