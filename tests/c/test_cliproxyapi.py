"""Tests for the CLIProxyAPI command-line package."""
from pathlib import Path
import re
import shutil
import subprocess

import pytest

from tests.lib.xpkg_parser import parse_xpkg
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
    assert_xim_add_succeeds,
    assert_xvm_registered,
)
from tests.lib.platform_utils import skip_if_not, under_test, xlings_home

PKG = "cliproxyapi"
PKG_FILE = "pkgs/c/cliproxyapi.lua"
VERSION = "8.1.11"
REPO = Path(__file__).resolve().parents[2]


def _run_lua(script, *args):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter is unavailable")
    return subprocess.run(
        [lua, "-", *args],
        input=script,
        text=True,
        capture_output=True,
        check=True,
        cwd=REPO,
    ).stdout


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_required_fields(self, meta):
        assert_required_fields(meta)

    @pytest.mark.static
    def test_valid_spec(self, meta):
        assert_valid_spec(meta)

    @pytest.mark.static
    def test_valid_type(self, meta):
        assert_valid_type(meta)

    @pytest.mark.static
    def test_no_typos(self):
        assert_no_typos(PKG_FILE)

    @pytest.mark.static
    def test_config_registers_package_name(self, meta):
        assert_config_registers_package_name(meta)

    @pytest.mark.static
    def test_official_release_resources_and_hook_behavior(self):
        _run_lua('''
import = function() end
assert(loadfile(arg[1]))()
assert(package.name == "cliproxyapi")
assert(package.programs[1] == "cli-proxy-api")
assert(package.xvm_enable == true)
assert(package.archs[1] == "x86_64" and package.archs[2] == "aarch64")
assert(package.xpm.linux.deps.runtime[1] == "xim:glibc@>=2.17")

local expected = {
    linux = {
        source = "https://github.com/router-for-me/CLIProxyAPI/releases/download/v${version}/CLIProxyAPI_${version}_linux_${arch_alias}.tar.gz",
        aliases = { x86_64 = "amd64", aarch64 = "aarch64" },
        hashes = {
            x86_64 = "413014c2c65798a49ba4d2727c981da440fb856a8416ca92cd0a0b96aaa65af2",
            aarch64 = "18ae208ace5df35ddf8ecfca82ef5dbf4aadedb02042ce4c836b5d7161934547",
        },
    },
    macosx = {
        source = "https://github.com/router-for-me/CLIProxyAPI/releases/download/v${version}/CLIProxyAPI_${version}_darwin_${arch_alias}.tar.gz",
        aliases = { x86_64 = "amd64", aarch64 = "aarch64" },
        hashes = {
            x86_64 = "9ed9d7baa7ffa1adbfbd8805f276c1e35dc0f93616d26431ae5198ca6be18113",
            aarch64 = "4994f1238622e926bc2434ae4491d5bcadc1153726bc389da638d915de7d6ae4",
        },
    },
    windows = {
        source = "https://github.com/router-for-me/CLIProxyAPI/releases/download/v${version}/CLIProxyAPI_${version}_windows_${arch_alias}.zip",
        aliases = { x86_64 = "amd64", aarch64 = "aarch64" },
        hashes = {
            x86_64 = "2b6d3d4e1cd219911cb55710a89d51c9b217e695e31726e9b224403640af1e7d",
            aarch64 = "eded1d670364b2e0d29d57018714c5f0aebbc3972f20659f2d7932b99254f5ac",
        },
    },
}
for platform, spec in pairs(expected) do
    local entry = assert(package.xpm[platform], "missing platform " .. platform)
    assert(entry.source == spec.source)
    assert(entry.latest.ref == "8.1.11")
    local version = assert(entry[entry.latest.ref])
    for arch, alias in pairs(spec.aliases) do
        assert(version.arch_alias[arch] == alias)
        local hash = assert(version.sha256[arch], "missing hash " .. platform .. "/" .. arch)
        assert(hash == spec.hashes[arch] and #hash == 64 and hash:match("^%x+$"))
        local url = entry.source:gsub("%${version}", "8.1.11"):gsub("%${arch_alias}", alias)
        local os_name = platform == "macosx" and "darwin" or platform
        local ext = platform == "windows" and "zip" or "tar.gz"
        assert(url == "https://github.com/router-for-me/CLIProxyAPI/releases/download/v8.1.11/CLIProxyAPI_8.1.11_" .. os_name .. "_" .. alias .. "." .. ext)
    end
    for arch in pairs(version.sha256) do assert(spec.hashes[arch], "unexpected architecture " .. arch) end
end

local files, dirs, moved, commands, adds, removes = {}, {}, {}, {}, {}, {}
local archive, install_dir = "/cache/release.tar.gz", "/xpkgs/cliproxyapi/8.1.11"
pkginfo = {
    name = function() return "cliproxyapi" end,
    version = function() return "8.1.11" end,
    install_file = function() return archive end,
    install_dir = function() return install_dir end,
}
os.isfile = function(path) return files[path] == true end
os.tryrm = function(path) dirs[path] = nil; files[path] = nil end
os.mv = function(source, target)
    assert(files[source], "missing extracted file: " .. source)
    files[source], files[target] = nil, true
    moved[#moved + 1] = {source, target}
end
fs = { mkdir_p = function(path) dirs[path] = true end }
system = { exec = function(command) commands[#commands + 1] = command end }
payload = {
    present = function(paths)
        for _, path in ipairs(paths) do if not files[install_dir .. "/" .. path] then return false end end
        return true
    end,
    require = function(paths)
        assert(#paths == 4)
        for _, path in ipairs(paths) do assert(files[install_dir .. "/" .. path], "missing required payload " .. path) end
    end,
    unpack = function(options)
        assert(next(options) == nil)
        for _, path in ipairs({"cli-proxy-api.exe", "config.example.yaml", "LICENSE", "README.md"}) do
            files[install_dir .. "/" .. path] = true
        end
    end,
}
xvm = {
    add = function(name, options) adds[#adds + 1] = {name, options} end,
    remove = function(name) removes[#removes + 1] = name end,
}
for _, name in ipairs({"cli-proxy-api", "config.example.yaml", "LICENSE", "README.md"}) do files["/cache/" .. name] = true end
assert(not installed())
assert(install())
assert(installed())
assert(#moved == 4 and #commands == 1 and commands[1] == 'chmod +x "' .. install_dir .. '/cli-proxy-api"')
assert(config())
assert(#adds == 1 and adds[1][1] == "cli-proxy-api" and adds[1][2].bindir == install_dir)
assert(uninstall())
assert(#removes == 1 and removes[1] == "cli-proxy-api")

files, dirs, moved, commands, adds, removes = {}, {}, {}, {}, {}, {}
archive, install_dir = "C:/cache/CLIProxyAPI.zip", "C:/xpkgs/cliproxyapi/8.1.11"
assert(not installed())
assert(install())
assert(installed())
assert(files[install_dir .. "/cli-proxy-api.exe"] and files[install_dir .. "/config.example.yaml"])
assert(#commands == 0, "Windows install must not start a server or run commands")
''', PKG_FILE)


class TestIsolation:
    @pytest.mark.isolation
    def test_no_exec_xvm(self):
        assert_no_exec_xvm(PKG_FILE)

    @pytest.mark.isolation
    def test_no_bashrc(self):
        assert_no_bashrc_modification(PKG_FILE)

    @pytest.mark.isolation
    def test_no_path_modification(self):
        assert_no_direct_path_modification(PKG_FILE)

    @pytest.mark.isolation
    def test_new_api(self):
        assert_uses_new_api(PKG_FILE)

    @pytest.mark.isolation
    def test_no_direct_package_manager(self):
        assert_no_direct_pkg_manager(PKG_FILE)

    @pytest.mark.isolation
    def test_portable_lua_and_libxpkg_imports(self):
        source = Path(PKG_FILE).read_text(encoding="utf-8")
        assert set(re.findall(r'import\("([^"]+)"\)', source)) <= {
            "xim.libxpkg.fs",
            "xim.libxpkg.pkginfo",
            "xim.libxpkg.system",
            "xim.libxpkg.xvm",
            "xim.pkgindex.payload",
        }
        assert not re.search(r"\b(?:path\.|is_host\(|os\.host\(|raise\()", source)


class TestIndex:
    @pytest.mark.index
    def test_xim_add(self):
        assert_xim_add_succeeds(PKG_FILE)

@pytest.mark.lifecycle
@skip_if_not("linux")
def test_install():
    assert_install_succeeds(under_test(PKG, VERSION))


@pytest.mark.verify
@skip_if_not("linux")
def test_cli_help_is_offline_and_reports_version():
    install_name = under_test(PKG, VERSION).split("@", 1)[0]
    namespace, name = install_name.split(":", 1)
    binary = Path(xlings_home()) / "data" / "xpkgs" / f"{namespace}-x-{name}" / VERSION / "cli-proxy-api"
    assert binary.is_file(), f"installed CLIProxyAPI executable missing: {binary}"
    result = subprocess.run([str(binary), "--help"], capture_output=True, text=True, timeout=15)
    assert result.returncode == 0, result.stderr
    assert "CLIProxyAPI Version: 8.1.11" in result.stdout + result.stderr


@pytest.mark.verify
@skip_if_not("linux")
def test_xvm_registration(monkeypatch):
    monkeypatch.setenv("XLINGS_TEST_SUBOS", "default")
    assert_xvm_registered("cli-proxy-api")
