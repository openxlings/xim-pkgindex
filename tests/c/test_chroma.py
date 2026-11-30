"""Chroma metadata, isolated hooks, and offline syntax-highlighting checks."""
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
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "chroma"
PKG_FILE = "pkgs/c/chroma.lua"
VERSION = "3.1.0"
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
        assert set(meta.platforms) == {"linux", "macosx", "windows"}

    @pytest.mark.static
    def test_complete_resources_and_licenses(self):
        _lua(r'''
import = function() end
assert(loadfile(arg[1]))()
assert(package.licenses[1] == "MIT" and package.licenses[2] == "OFL-1.1")
assert(#package.licenses == 2)
assert(#package.archs == 2)
local au = package.extensions.autoupdate
assert(au.source == package.repo .. "/releases")
assert(au.resources.CN == nil)
local count = 0
for platform, upstream_os in pairs({linux="linux", macosx="darwin", windows="windows"}) do
    local section = assert(package.xpm[platform])
    assert(section.latest.ref == "3.1.0")
    local entry = assert(section[section.latest.ref])
    assert(section.deps == nil)
    for arch, alias in pairs({x86_64="amd64", aarch64="arm64"}) do
        assert(entry.arch_alias[arch] == alias)
        local digest = assert(entry.sha256[arch])
        assert(#digest == 64 and digest:match("^[0-9a-f]+$"))
        local resolved = section.source:gsub("%${version}", section.latest.ref):gsub("%${arch_alias}", alias)
        local expected = package.repo .. "/releases/download/v3.1.0/chroma-3.1.0-" .. upstream_os .. "-" .. alias .. ".tar.gz"
        assert(resolved == expected)
        local updated = au.resources.GLOBAL.url[platform][arch]:gsub("%${tag}", "v3.1.0"):gsub("%${version}", "3.1.0")
        assert(updated == resolved)
        count = count + 1
    end
end
assert(count == 6)
''')

    @pytest.mark.static
    @pytest.mark.parametrize("platform", ["linux", "darwin", "windows"])
    def test_hooks_require_complete_payload(self, platform):
        _lua(r'''
import = function() end
winpath = assert(loadfile("libs/winpath.lua"))()
payload = assert(loadfile("libs/payload.lua"))()
assert(loadfile(arg[1]))()
local win = arg[2] == "windows"
local root = win and "C:/isolated home" or "/isolated home"
local dir = root .. "/data/chroma/3.1.0"
local archive = root .. "/cache/chroma-3.1.0-" .. arg[2] .. "-amd64.tar.gz"
local exe = win and "chroma.exe" or "chroma"
local files = {[archive]=true}
local commands, adds, removes = {}, {}, {}
local extract = true
pkginfo = {
    name = function() return "chroma" end,
    install_file = function() return archive end,
    install_dir = function() return dir end,
}
os.isfile = function(p) return files[p] == true end
os.getenv = function(k) return k == "SystemRoot" and "D:/Windows" or nil end
os.tryrm = function(p)
    for f in pairs(files) do
        if f:sub(1, #p + 1) == p .. "/" then files[f] = nil end
    end
end
fs = {mkdir_p = function() end}
system = {exec = function(command)
    table.insert(commands, command)
    if extract then
        for _, file in ipairs({exe, "COPYING", "README.md"}) do
            files[dir .. "/" .. file] = true
        end
    end
end}
xvm = {
    add = function(name, options) table.insert(adds, {name, options}) end,
    remove = function(name) table.insert(removes, name) end,
}
assert(not installed())
assert(install())
assert(installed())
if win then
    assert(#commands == 1)
    assert(commands[1] == '"D:\\Windows\\System32\\tar.exe" -xzf "' .. winpath.native(archive) .. '" -C "' .. winpath.native(dir) .. '"')
else
    assert(#commands == 2)
    assert(commands[1] == 'tar -xzf "' .. archive .. '" -C "' .. dir .. '"')
    assert(commands[2] == 'chmod +x "' .. dir .. '/chroma"')
end
for _, file in ipairs({exe, "COPYING", "README.md"}) do
    files[dir .. "/" .. file] = nil
    assert(not installed(), "must reject missing " .. file)
    files[dir .. "/" .. file] = true
end
assert(config())
assert(#adds == 1 and adds[1][1] == "chroma" and adds[1][2].bindir == dir)
assert(uninstall())
assert(#removes == 1 and removes[1] == "chroma")
extract = false
local ok, err = pcall(install)
assert(not ok and tostring(err):find(exe, 1, true), "empty extraction must fail with missing executable")
files[archive] = nil
ok, err = pcall(install)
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
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.system",
            "xim.libxpkg.xvm", "xim.pkgindex.payload", "xim.pkgindex.winpath",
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
    def _run(self, *args, source=None):
        suffix = ".exe" if os.name == "nt" else ""
        subos = os.environ.get("XLINGS_TEST_SUBOS", "current")
        shim = Path(xlings_home()) / "subos" / subos / "bin" / (PKG + suffix)
        assert shim.is_file(), f"Missing isolated shim: {shim}"
        return subprocess.run(
            [str(shim), *args], input=source, text=True, encoding="utf-8",
            capture_output=True, check=True, timeout=15,
        ).stdout

    @pytest.mark.verify
    def test_version(self):
        assert os.environ.get("XLINGS_TEST_VERSION", VERSION) in self._run("--version")

    @pytest.mark.verify
    def test_python_html_highlighting(self):
        html = self._run("--lexer", "python", "--html", "--html-only", source='print("hello <world>")\n')
        assert '<pre class="chroma">' in html
        assert '<span class="nb">print</span>' in html
        assert "&lt;world&gt;" in html
        assert "<world>" not in html

    @pytest.mark.verify
    def test_filename_lexer_and_json_tokens(self):
        source = 'print("hello")\n'
        tokens = json.loads(self._run("--filename", "example.py", "--json", source=source))
        assert {"type": "NameBuiltin", "value": "print"} in tokens
        assert {"type": "LiteralStringDouble", "value": '"hello"'} in tokens
        assert "".join(token["value"] for token in tokens) == source
