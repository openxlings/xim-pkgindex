"""Krew: official binary layouts, isolated routes, and offline plugin listing."""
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
from tests.lib.platform_utils import current_platform, under_test
from tests.lib.xpkg_parser import parse_xpkg

PKG = "krew"
PKG_FILE = "pkgs/k/krew.lua"
VERSION = "0.5.0"
REPO = Path(__file__).resolve().parents[2]
SUPPORTED = pytest.mark.skipif(
    current_platform() not in {"linux", "windows"},
    reason="Krew requires an index-provided Git runtime (Linux/Windows only)",
)


def _lua(script, *args):
    lua = shutil.which("lua5.4") or shutil.which("lua5.3") or shutil.which("lua")
    assert lua, "Lua 5.3+ is required to verify resource and hook contracts"
    result = subprocess.run(
        [lua, "-", *args], input=script, cwd=REPO,
        capture_output=True, text=True, timeout=10,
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
        assert_valid_type(meta)
        assert_no_typos(PKG_FILE)
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)
        assert meta.spec == "2"
        assert meta.programs == ["krew", "kubectl-krew"]

    @pytest.mark.static
    def test_resources_and_updater_agree(self):
        _lua('''
import = function() end
dofile(arg[1])
assert(package.ci.mirror == true)
assert(#package.archs == 2 and package.archs[1] == "x86_64" and package.archs[2] == "aarch64")
assert(package.xpm.macosx == nil, "macOS has no satisfiable Git provider")
local urls = package.extensions.autoupdate.resources
assert(urls.CN == nil, "no unverified CN mirror")
assert(urls.GLOBAL.url.macosx == nil)
local expected = {
    linux = {
        x86_64 = { "amd64", "5d5a221fffdf331d1c5c68d9917530ecd102e0def5b5a6d62eeed1c404efb28a" },
        aarch64 = { "arm64", "ab7a98b992424e76b6c162f8b67fb76c4b1e243598aa2807bdf226752f964548" },
    },
    windows = {
        x86_64 = { "amd64", "1fbbb665b61d8a42246818eca47b160f1eab20fe9a3673974d1f28a73bcaddf7" },
    },
}
local count = 0
for platform, arches in pairs(expected) do
    local p = assert(package.xpm[platform])
    assert(p.latest.ref == "0.5.0")
    assert(#p.deps.runtime == 1 and p.deps.runtime[1] == "xim:git")
    local version = p[p.latest.ref]
    for arch, resource in pairs(arches) do
        assert(version.arch_alias[arch] == resource[1])
        assert(version.sha256[arch] == resource[2])
        local resolved = package.xpm.source:gsub("%${version}", p.latest.ref)
            :gsub("%${os}", platform):gsub("%${arch_alias}", resource[1])
        assert(urls.GLOBAL.url[platform][arch]:gsub("%${tag}", "v0.5.0") == resolved)
        count = count + 1
    end
    for arch in pairs(version.sha256) do assert(arches[arch], "unexpected architecture") end
    for arch in pairs(urls.GLOBAL.url[platform]) do assert(arches[arch], "unexpected updater architecture") end
end
assert(count == 3)
''', PKG_FILE)

    @pytest.mark.static
    @pytest.mark.parametrize("target", ["linux_amd64", "linux_arm64", "windows_amd64"])
    def test_flat_payload_and_real_alias(self, target):
        _lua('''
import = function() end
winpath = dofile("libs/winpath.lua")
payload = dofile("libs/payload.lua")
dofile(arg[1])
local target = arg[2]
local windows = target:match("^windows_") ~= nil
local prefix = windows and "C:/" or "/"
local dir = prefix .. "packages/krew/0.5.0"
local archive = prefix .. "cache/krew-" .. target .. ".tar.gz"
local original = "krew-" .. target .. (windows and ".exe" or "")
local executable = windows and "krew.exe" or "krew"
local files, commands, adds, removes = {}, {}, {}, {}
pkginfo = {
    install_dir = function() return dir end,
    install_file = function() return archive end,
    name = function() return "krew" end,
}
os.getenv = function(name) return name == "SystemRoot" and "C:\\\\Windows" or nil end
os.isfile = function(path) return files[path] == true end
os.tryrm = function() files = {} end
os.mv = function(src, dst)
    assert(files[src], "moving nonexistent binary")
    files[src] = nil
    files[dst] = true
end
fs = { mkdir_p = function() end }
system = { exec = function(command)
    commands[#commands + 1] = command
    files[dir .. "/" .. original] = true
    files[dir .. "/LICENSE"] = true
end }
xvm = {
    add = function(name, options) adds[name] = options end,
    remove = function(name) removes[name] = true end,
}
assert(not installed())
assert(install())
assert(installed())
assert(#commands == 1)
if windows then
    assert(commands[1]:find("C:\\\\Windows\\\\System32\\\\tar.exe", 1, true) == 1)
else
    assert(commands[1] == 'tar -xzf "' .. archive .. '" -C "' .. dir .. '"')
end
assert(files[dir .. "/" .. executable] and not files[dir .. "/" .. original])
assert(config())
assert(adds.krew.bindir == dir and adds.krew.alias == nil)
assert(adds["kubectl-krew"].bindir == dir and adds["kubectl-krew"].alias == "krew")
assert(uninstall())
assert(removes.krew and removes["kubectl-krew"])
files[dir .. "/LICENSE"] = nil
assert(not installed(), "the full payload must be present")
system.exec = function() end
local ok, err = pcall(install)
assert(not ok and tostring(err):find(original, 1, true), "missing payload must fail by name")
''', PKG_FILE, target)


class TestIsolation:
    @pytest.mark.isolation
    @pytest.mark.parametrize("check", [
        assert_no_exec_xvm,
        assert_no_bashrc_modification,
        assert_no_direct_path_modification,
        assert_no_direct_pkg_manager,
        assert_uses_new_api,
    ])
    def test_policy(self, check):
        check(PKG_FILE)

    @pytest.mark.isolation
    def test_no_bootstrap_or_private_api(self, meta):
        assert set(meta.imports) == {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.system",
            "xim.libxpkg.xvm", "xim.pkgindex.payload", "xim.pkgindex.winpath",
        }
        assert not re.search(
            r"\b(?:path\.|os\.(?:host|arch|curdir|execv|exists)\(|raise\(|is_host\()",
            meta.raw_content,
        )
        assert not re.search(r"krew\s+install|git\s+clone|KREW_ROOT|\.bashrc", meta.raw_content)


class TestIndex:
    @pytest.mark.index
    def test_add(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    @SUPPORTED
    def test_install(self):
        assert_install_succeeds(under_test(PKG, VERSION), timeout=300)


@pytest.fixture
def krew_env(tmp_path):
    home = tmp_path / "home"
    home.mkdir()
    return {
        **os.environ,
        "HOME": str(home), "USERPROFILE": str(home),
        "XDG_CONFIG_HOME": str(tmp_path / "config"),
        "XDG_CACHE_HOME": str(tmp_path / "cache"),
        "KREW_ROOT": str(tmp_path / "krew"),
        "KREW_NO_UPGRADE_CHECK": "1",
    }


def _run(command, *args, env):
    result = subprocess.run(
        [command, *args], env=env, text=True, capture_output=True, timeout=15,
    )
    assert result.returncode == 0, result.stdout + result.stderr
    return result.stdout


@SUPPORTED
class TestVerify:
    @pytest.mark.verify
    @pytest.mark.parametrize("command", ["krew", "kubectl-krew"])
    def test_help_and_version(self, command, krew_env):
        assert "kubectl plugin manager" in _run(command, "--help", env=krew_env)
        root = Path(krew_env["KREW_ROOT"])
        assert not root.exists(), "help must not initialize state"
        version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        assert f"v{version}" in _run(command, "version", env=krew_env)
        # Upstream version's persistent pre-run creates empty state directories,
        # but must not clone an index or install a plugin.
        for name in ("index", "receipts", "store", "bin"):
            assert (root / name).is_dir()
            assert list((root / name).iterdir()) == []

    @pytest.mark.verify
    def test_list_local_empty_index(self, krew_env):
        root = Path(krew_env["KREW_ROOT"])
        index = root / "index" / "default"
        index.mkdir(parents=True)
        _run("git", "init", "--quiet", str(index), env=krew_env)
        assert _run("krew", "list", env=krew_env).strip() == ""
        assert _run("kubectl-krew", "list", env=krew_env).strip() == ""
        assert (root / "receipts").is_dir()
        assert list((root / "receipts").iterdir()) == []
        assert list((root / "store").iterdir()) == []
        assert list((root / "bin").iterdir()) == []

    @pytest.mark.verify
    @pytest.mark.parametrize("command", ["krew", "kubectl-krew"])
    def test_registered(self, command):
        assert_xvm_registered(command)
