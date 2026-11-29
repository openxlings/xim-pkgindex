"""Native GitHub MCP Server packaging; verification needs no credentials or server."""
import json
import os
from pathlib import Path
import re
import shutil
import subprocess

import pytest

from tests.lib.assertions import (
    assert_no_bashrc_modification,
    assert_no_direct_path_modification,
    assert_no_direct_pkg_manager,
    assert_no_exec_xvm,
    assert_no_typos,
    assert_platform_supported,
    assert_required_fields,
    assert_uses_new_api,
    assert_valid_spec,
    assert_valid_type,
    assert_valid_xvm_node_kinds,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "github-mcp-server"
PKG_FILE = "pkgs/g/github-mcp-server.lua"
ROOT = Path(__file__).resolve().parents[2]


def _run_lua(script):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter is unavailable")
    subprocess.run(
        [lua, "-", PKG_FILE], input=script, text=True, capture_output=True,
        check=True, cwd=ROOT, timeout=15,
    )


def _xlings(*args):
    proc = subprocess.run(
        ["xlings", *args, "--agent"], text=True, capture_output=True,
        cwd=ROOT, timeout=180,
    )
    output = proc.stdout + proc.stderr
    assert proc.returncode == 0, output
    assert not re.search(r"\[error\]|failed:", output, re.IGNORECASE), output
    return output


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
        assert_valid_xvm_node_kinds(meta)
        assert_no_typos(PKG_FILE)
        for platform in ("linux", "macosx", "windows"):
            assert_platform_supported(meta, platform)

    @pytest.mark.static
    def test_resources_and_updater_agree(self):
        _run_lua(r'''
function import() end
assert(loadfile(arg[1]))()
assert(package.name == "github-mcp-server")
assert(package.xvm_enable and #package.programs == 1 and package.programs[1] == package.name)
assert(#package.archs == 2 and package.archs[1] == "x86_64" and package.archs[2] == "aarch64")
local auto = package.extensions.autoupdate
assert(auto.source == "https://github.com/github/github-mcp-server/releases")
assert(auto.resources.CN == nil and auto.resources.GLOBAL.required == true)
local names = { linux = "Linux", macosx = "Darwin", windows = "Windows" }
local hashes = {
    linux = {
        x86_64 = "c420926e6a59bf29b18eb80c36f0f48fafb733c3c008bb1d487c294f4d3c6fd7",
        aarch64 = "6f79d97406ab6ac5a19f418f25ad5eca2a739f8d651d3b59595cbb90c0b8b648",
    },
    macosx = {
        x86_64 = "38acb7d9794fde8e0bfe808ac2e6e3c99cd5d8191b7704758da7f9e6a476edf4",
        aarch64 = "dbe8322b27ab50af8e378e0ceebabb98512ac481e498bd5d239d95a8c2a8a93e",
    },
    windows = {
        x86_64 = "15b658171f82622975f9d72037c7ad1ce8a5124cd1d516925c19c908a5b646d8",
        aarch64 = "0476af53024a9d9256737592b1e4b70cfb7bd815fd9d43cec4213b6b74856abf",
    },
}
local count = 0
for platform, osname in pairs(names) do
    local p = assert(package.xpm[platform])
    local version = assert(p.latest.ref)
    assert(version == "2.3.0" and p.deps == nil)
    local entry = assert(p[version])
    for arch, alias in pairs({ x86_64 = "x86_64", aarch64 = "arm64" }) do
        local ext = platform == "windows" and ".zip" or ".tar.gz"
        local expected = "https://github.com/github/github-mcp-server/releases/download/v" .. version
            .. "/github-mcp-server_" .. osname .. "_" .. alias .. ext
        assert(entry.arch_alias[arch] == alias)
        assert(entry.sha256[arch] == hashes[platform][arch])
        assert(p.source:gsub("%${version}", version):gsub("%${arch_alias}", alias) == expected)
        assert(auto.resources.GLOBAL.url[platform][arch]:gsub("%${tag}", "v" .. version) == expected)
        count = count + 1
    end
    for arch in pairs(entry.sha256) do assert(hashes[platform][arch]) end
end
assert(count == 6)
''')

    @pytest.mark.static
    def test_hooks_validate_payload_and_cleanup(self):
        _run_lua(r'''
function import() end
local files, moves, commands, calls = {}, {}, {}, {}
local archive = "/download/github-mcp-server_Linux_x86_64.tar.gz"
local dir = "/store/github-mcp-server/2.3.0"
local host, extract_ok = "linux", true
pkginfo = {
    name = function() return "github-mcp-server" end,
    install_file = function() return archive end,
    install_dir = function() return dir end,
}
os.host = function() return host end
os.getenv = function(key) if key == "SystemRoot" then return "C:\\Windows" end end
os.isfile = function(p) return files[p] == true end
os.tryrm = function(p)
    for name in pairs(files) do
        if name:sub(1, #p + 1) == p .. "/" then files[name] = nil end
    end
end
os.mv = function(src, dst)
    assert(files[src], src)
    files[dst], files[src] = true, nil
    moves[#moves + 1] = dst
end
fs = { mkdir_p = function() end }
log = { info = function() end }
winpath = assert(loadfile("libs/winpath.lua"))()
system = { exec = function(cmd)
    commands[#commands + 1] = cmd
    if host == "windows" and extract_ok then
        for _, name in ipairs({ "github-mcp-server.exe", "LICENSE", "README.md" }) do
            files[dir .. "/" .. name] = true
        end
    end
end }
payload = assert(loadfile("libs/payload.lua"))()
shell = assert(loadfile("libs/shell.lua"))()
xvm = {
    add = function(name, opt) calls[#calls + 1] = { "add", name, opt.bindir } end,
    remove = function(name) calls[#calls + 1] = { "remove", name } end,
}
assert(loadfile(arg[1]))()
assert(not installed())
for _, osname in ipairs({ "Linux", "Darwin" }) do
    for _, arch in ipairs({ "x86_64", "arm64" }) do
        files, moves, commands = {}, {}, {}
        archive = "/download/github-mcp-server_" .. osname .. "_" .. arch .. ".tar.gz"
        for _, name in ipairs({ "github-mcp-server", "LICENSE", "README.md" }) do
            files["/download/" .. name] = true
        end
        assert(install() and installed())
        assert(#moves == 3 and #commands == 1 and commands[1]:find("chmod", 1, true))
        files[dir .. "/LICENSE"] = nil
        assert(not installed())
        files[dir .. "/LICENSE"] = true
        files[dir .. "/README.md"] = nil
        assert(not installed())
    end
end
for _, arch in ipairs({ "x86_64", "arm64" }) do
    files, commands = {}, {}
    host, archive = "windows", "C:\\download\\github-mcp-server_Windows_" .. arch .. ".zip"
    assert(install() and installed())
    assert(#commands == 1 and commands[1]:find("\\System32\\tar.exe", 1, true))
    assert(not commands[1]:find("strip-components", 1, true))
end
files, commands, extract_ok = {}, {}, false
local ok, message = pcall(install)
assert(not ok and message:find("files missing", 1, true))
assert(not installed())
host, archive = "linux", "/download/github-mcp-server_Linux_x86_64.tar.gz"
ok, message = pcall(install)
assert(not ok and message:find("extracted binary not found", 1, true))
-- A partially extracted POSIX archive must fail, not register an empty package.
files = { ["/download/github-mcp-server"] = true }
ok, message = pcall(install)
assert(not ok and message:find("LICENSE", 1, true) and message:find("README.md", 1, true))
assert(config() and uninstall())
assert(#calls == 2 and calls[1][1] == "add" and calls[1][2] == "github-mcp-server" and calls[1][3] == dir)
assert(calls[2][1] == "remove" and calls[2][2] == "github-mcp-server")
''')


class TestIsolation:
    @pytest.mark.isolation
    def test_no_host_configuration_changes(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        source = (ROOT / PKG_FILE).read_text(encoding="utf-8")
        assert set(re.findall(r'import\("([^"]+)"\)', source)) == {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.xvm",
            "xim.pkgindex.payload", "xim.pkgindex.shell",
        }
        assert not re.search(r'\b(?:path\.|is_host\(|os\.host\(|try\s*\{|raise\()', source)
        assert "GITHUB_PERSONAL_ACCESS_TOKEN" not in source
        assert "mcpServers" not in source


class TestIndex:
    @pytest.mark.index
    def test_register(self):
        _xlings("config", "--add-xpkg", str(ROOT / PKG_FILE))


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        _xlings("install", under_test(PKG), "--yes")


class TestVerify:
    @staticmethod
    def _run(*args):
        suffix = ".exe" if os.name == "nt" else ""
        subos = Path(xlings_home()) / "subos"
        names = (os.environ.get("XLINGS_TEST_SUBOS", "current"), "default")
        shim = next((subos / name / "bin" / (PKG + suffix)
                     for name in names if (subos / name / "bin" / (PKG + suffix)).is_file()), None)
        assert shim, f"Missing {PKG} shim in {subos}"
        env = {key: value for key, value in os.environ.items()
               if key not in {"GITHUB_PERSONAL_ACCESS_TOKEN", "GITHUB_TOKEN", "GH_TOKEN", "GH_ENTERPRISE_TOKEN"}}
        proc = subprocess.run(
            [str(shim), *args], capture_output=True, text=True, encoding="utf-8",
            stdin=subprocess.DEVNULL, env=env, timeout=15,
        )
        assert proc.returncode == 0, proc.stdout + proc.stderr
        return proc.stdout + proc.stderr

    @pytest.mark.verify
    def test_version(self):
        version = os.environ.get("XLINGS_TEST_VERSION", "2.3.0")
        assert f"Version: {version}" in self._run("--version")

    @pytest.mark.verify
    def test_help_without_credentials(self):
        output = self._run("--help")
        assert "stdio" in output and "list-scopes" in output

    @pytest.mark.verify
    def test_local_scope_inventory_without_credentials(self):
        inventory = json.loads(self._run("list-scopes", "--toolsets=repos", "--read-only", "--output=json"))
        tools = inventory["tools"]
        assert tools and inventory["read_only"] is True
        assert all(tool["read_only"] is True and tool["toolset"] == "repos" for tool in tools)
        assert "get_file_contents" in {tool["name"] for tool in tools}
        assert inventory["unique_scopes"] == ["repo"]
