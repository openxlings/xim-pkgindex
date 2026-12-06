"""Reviewdog's verified six-target tarballs and token-free local reporting."""
import json
import os
from pathlib import Path
import re
import shutil
import subprocess

import pytest

from tests.lib.xpkg_parser import parse_xpkg
from tests.lib.assertions import (
    assert_required_fields, assert_valid_spec, assert_valid_type, assert_no_typos,
    assert_valid_xvm_node_kinds, assert_config_registers_package_name,
    assert_no_exec_xvm, assert_no_bashrc_modification,
    assert_no_direct_path_modification, assert_uses_new_api,
    assert_no_direct_pkg_manager,
)
from tests.lib.platform_utils import under_test, xlings_home

PKG = "reviewdog"
PKG_FILE = "pkgs/r/reviewdog.lua"
VERSION = "0.21.3"
REPO = Path(__file__).resolve().parents[2]


def _xlings(*args):
    suffix = ".exe" if os.name == "nt" else ""
    binary = Path(xlings_home()) / "bin" / ("xlings" + suffix)
    command = str(binary) if binary.is_file() else shutil.which("xlings")
    assert command, "xlings is required"
    result = subprocess.run(
        [command, *args, "--agent"], capture_output=True, text=True,
        encoding="utf-8", errors="replace", timeout=180,
    )
    output = result.stdout + result.stderr
    assert result.returncode == 0 and "[error]" not in output.lower(), output
    return output


def _lua(script):
    binary = shutil.which("lua5.4") or shutil.which("lua")
    if not binary:
        pytest.skip("Lua interpreter is unavailable")
    result = subprocess.run(
        [binary, "-", PKG_FILE, VERSION], input=script, text=True,
        capture_output=True, cwd=REPO, timeout=15,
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

    @pytest.mark.static
    def test_matrix_and_autoupdate(self, meta):
        assert set(meta.platforms) == {"linux", "macosx", "windows"}
        _lua('''
import = function() end
dofile(arg[1])
assert(package.repo == "https://github.com/reviewdog/reviewdog")
assert(package.xvm_enable and package.programs[1] == "reviewdog")
local auto = package.extensions.autoupdate
assert(auto.source == package.repo .. "/releases")
assert(auto.resources.GLOBAL.required and auto.resources.CN == nil)
local hashes, count = {}, 0
for platform, upstream in pairs({linux="Linux", macosx="Darwin", windows="Windows"}) do
    local section = package.xpm[platform]
    assert(section.latest.ref == arg[2] and section.deps == nil)
    local version = section[arg[2]]
    local n = 0
    for arch, alias in pairs({x86_64="x86_64", aarch64="arm64"}) do
        assert(version.arch_alias[arch] == alias)
        local hash = assert(version.sha256[arch])
        assert(#hash == 64 and hash:match("^%x+$") and not hashes[hash])
        hashes[hash] = true
        local expected = package.repo .. "/releases/download/v" .. arg[2]
            .. "/reviewdog_" .. arg[2] .. "_" .. upstream .. "_" .. alias .. ".tar.gz"
        local resolved = section.source.GLOBAL:gsub("%${version}", arg[2]):gsub("%${arch_alias}", alias)
        assert(resolved == expected)
        assert(auto.resources.GLOBAL.url[platform][arch]:gsub("%${tag}", "v" .. arg[2]):gsub("%${version}", arg[2]) == expected)
        count = count + 1
    end
    for _ in pairs(version.sha256) do n = n + 1 end
    assert(n == 2)
end
assert(count == 6)
''')

    @pytest.mark.static
    def test_tar_hooks_and_incomplete_payload(self):
        _lua(r'''
import = function() end
winpath = assert(loadfile("libs/winpath.lua"))()
payload = assert(loadfile("libs/payload.lua"))()
dofile(arg[1])
local files, commands, moves, adds, removes
local archive, dir, ext
local omit_readme = false
pkginfo = {
    name = function() return "reviewdog" end,
    install_file = function() return archive end,
    install_dir = function() return dir end,
}
os.getenv = function(key) if key == "SystemRoot" then return "C:/Windows" end end
os.isfile = function(file) return files[file] == true end
os.tryrm = function() end
os.mv = function(src, dst)
    assert(files[src], "missing source " .. src)
    files[src], files[dst] = nil, true
    table.insert(moves, {src, dst})
end
fs = {mkdir_p = function() end}
system = {exec = function(command)
    table.insert(commands, command)
    if command:find(" -xf ", 1, true) then
        files[dir .. "/reviewdog" .. ext], files[dir .. "/LICENSE"] = true, true
        if not omit_readme then files[dir .. "/README.md"] = true end
    end
end}
xvm = {
    add = function(name, opt) table.insert(adds, {name, opt}) end,
    remove = function(name) table.insert(removes, name) end,
}
for _, platform in ipairs({"Linux", "Darwin", "Windows"}) do
    for _, arch in ipairs({"x86_64", "arm64"}) do
        files, commands, moves, adds, removes = {}, {}, {}, {}, {}
        local windows = platform == "Windows"
        ext = windows and ".exe" or ""
        archive = (windows and "C:/cache/" or "/cache/") .. "reviewdog_0.21.3_" .. platform .. "_" .. arch .. ".tar.gz"
        dir = windows and "C:/xpkgs/reviewdog/0.21.3" or "/xpkgs/reviewdog/0.21.3"
        files[archive] = true
        assert(not installed())
        assert(install() and installed())
        assert(#commands == (windows and 1 or 2))
        if windows then
            assert(commands[1] == [[C:\Windows\System32\tar.exe -xf "]] .. winpath.native(archive) .. '" -C "' .. winpath.native(dir) .. '"')
        else
            assert(commands[1] == 'tar -xf "' .. archive .. '" -C "' .. dir .. '"')
            assert(commands[2] == 'chmod +x "' .. dir .. '/reviewdog"')
        end
        assert(config() and adds[1][1] == "reviewdog" and adds[1][2].bindir == dir)
        assert(uninstall() and removes[1] == "reviewdog")
        files[dir .. "/LICENSE"] = nil
        assert(not installed(), "license is part of the payload")
        files, commands, moves = {}, {}, {}
        local parent = archive:match("^(.*)/[^/]+$")
        for _, file in ipairs({"reviewdog" .. ext, "LICENSE", "README.md"}) do files[parent .. "/" .. file] = true end
        assert(install() and installed() and #moves == 3)
    end
end
files = {}
assert(not pcall(install), "missing archive must fail")
files[archive] = true
omit_readme = true
assert(not pcall(install), "incomplete extraction must fail")
''')


class TestIsolation:
    @pytest.mark.isolation
    def test_isolation(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        source = Path(PKG_FILE).read_text(encoding="utf-8")
        assert set(re.findall(r'import\("([^"]+)"\)', source)) <= {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.system",
            "xim.libxpkg.xvm", "xim.pkgindex.payload", "xim.pkgindex.winpath",
        }
        assert not re.search(r'\b(?:path\.|is_host\(|os\.host\(|raise\()', source)


class TestIndex:
    @pytest.mark.index
    def test_register(self):
        _xlings("config", "--add-xpkg", str(REPO / PKG_FILE))


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        _xlings("install", under_test(PKG, VERSION), "--yes")


class TestVerify:
    def _shim(self):
        subos = os.environ.get("XLINGS_TEST_SUBOS", "current")
        bindir = Path(xlings_home()) / "subos" / subos / "bin"
        if not bindir.is_dir():
            bindir = bindir.parent.parent / "default" / "bin"
        shim = bindir / (PKG + (".exe" if os.name == "nt" else ""))
        assert shim.is_file(), f"Missing installed shim: {shim}"
        return shim

    @pytest.mark.verify
    def test_version_and_help(self):
        version = subprocess.run([str(self._shim()), "--version"], capture_output=True, text=True, timeout=15)
        assert version.returncode == 0, version.stderr
        assert os.environ.get("XLINGS_TEST_VERSION", VERSION) in version.stdout
        help_result = subprocess.run([str(self._shim()), "--help"], capture_output=True, text=True, timeout=15)
        # Upstream uses Go's flag package, whose help response exits with 2.
        assert help_result.returncode in (0, 2)
        assert "reviewdog [flags]" in help_result.stdout + help_result.stderr

    @pytest.mark.verify
    def test_xvm_registered(self):
        registry = self._shim().parent.parent / ".xlings.json"
        workspace = json.loads(registry.read_text(encoding="utf-8"))["workspace"]
        node = workspace[PKG]
        assert node["active"] in node["installed"]
        assert node["active"].split(":")[-1] == os.environ.get("XLINGS_TEST_VERSION", VERSION)

    @pytest.mark.verify
    def test_token_free_local_reporter(self, tmp_path):
        env = {key: value for key, value in os.environ.items()
               if not key.startswith(("REVIEWDOG_", "GITHUB_", "GITLAB_", "CI_"))}
        diagnostic = "sample.go:1:2: offline reviewdog diagnostic\n"
        result = subprocess.run(
            [str(self._shim()), "-efm=%f:%l:%c: %m", "-reporter=local", "-filter-mode=nofilter"],
            input=diagnostic, capture_output=True, text=True, cwd=tmp_path, env=env, timeout=15,
        )
        assert result.returncode == 0, result.stderr
        assert result.stdout == diagnostic
        assert not result.stderr
