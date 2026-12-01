"""Tests for pet's official binaries and isolated snippet workflow."""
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
    assert_no_exec_xvm,
    assert_no_typos,
    assert_required_fields,
    assert_uses_new_api,
    assert_valid_spec,
    assert_valid_type,
    assert_xim_add_succeeds,
)
from tests.lib.platform_utils import current_arch, current_platform, under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "pet"
PKG_FILE = "pkgs/p/pet.lua"
VERSION = "1.0.1"
REPO = Path(__file__).resolve().parents[2]
SUPPORTED = {("linux", "x86_64"), ("windows", "x86_64"), ("macosx", "arm64")}
NATIVE = pytest.mark.skipif(
    (current_platform(), current_arch()) not in SUPPORTED,
    reason="pet is limited to the architectures currently supplied by xim:fzf",
)


def _lua(script):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter is unavailable")
    subprocess.run([lua, "-", PKG_FILE], input=script, text=True,
                   capture_output=True, check=True, cwd=REPO)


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
        assert_no_typos(PKG_FILE)

    @pytest.mark.static
    def test_resources_dependencies_and_updater_match(self):
        _lua('''
import = function() end
assert(loadfile(arg[1]))()
assert(package.spec == "2" and package.xvm_enable)
assert(package.programs[1] == "pet" and #package.programs == 1)
local au = package.extensions.autoupdate
assert(au.source == "https://github.com/knqyf263/pet/releases")
assert(au.resources.GLOBAL.required and not au.resources.CN)
local matrix = {linux = {x86_64 = "amd64"}, macosx = {aarch64 = "arm64"}, windows = {x86_64 = "amd64"}}
local count = 0
for platform, arches in pairs(matrix) do
    local p = assert(package.xpm[platform])
    assert(p.latest.ref == "1.0.1")
    if platform == "linux" then
        assert(p.deps.runtime[1] == "xim:fzf")
        assert(p.deps.runtime[2] == "xim:glibc@>=2.39" and #p.deps.runtime == 2)
        assert(p.deps.build[1] == "xim:patchelf@>=0.19.3" and #p.deps.build == 1)
    else
        assert(p.deps[1] == "xim:fzf" and #p.deps == 1)
    end
    local entry = p[p.latest.ref]
    for arch, alias in pairs(arches) do
        assert(entry.arch_alias[arch] == alias)
        local sha = assert(entry.sha256[arch])
        assert(#sha == 64 and sha:match("^%x+$"))
        local expected = p.source.GLOBAL:gsub("%%${version}", "1.0.1"):gsub("%%${arch_alias}", alias)
        local actual = au.resources.GLOBAL.url[platform][arch]:gsub("%%${tag}", "v1.0.1"):gsub("%%${version}", "1.0.1")
        assert(expected == actual)
        count = count + 1
    end
    for _, arch in ipairs({"x86_64", "aarch64"}) do
        if not arches[arch] then
            assert(not entry.sha256[arch] and not entry.arch_alias[arch])
            assert(not au.resources.GLOBAL.url[platform][arch])
        end
    end
end
assert(count == 3)
'''.replace("%%", "%"))

    @pytest.mark.static
    @pytest.mark.parametrize("windows", [False, True])
    def test_hooks_require_real_files_and_register_symmetrically(self, windows):
        script = r'''
import = function() end
payload = assert(loadfile("libs/payload.lua"))()
assert(loadfile(arg[1]))()
local exe = WINDOWS and "pet.exe" or "pet"
local platform = WINDOWS and "windows" or "linux"
local files, dirs = {}, {}
pkginfo = {
    install_file = function() return "/cache/pet_1.0.1_" .. platform .. "_amd64.tar.gz" end,
    install_dir = function() return "/installed/pet" end,
    name = function() return "pet" end,
}
os.isfile = function(p) return files[p] == true end
os.isdir = function(p) return dirs[p] == true end
os.tryrm = function() end
fs = {mkdir_p = function(p) dirs[p] = true end}
os.mv = function(src, dst)
    assert(files[src] or dirs[src], "missing source: " .. src)
    if files[src] then files[src] = nil; files[dst] = true end
    if dirs[src] then dirs[src] = nil; dirs[dst] = true end
end
local added, removed
xvm = {
    add = function(name, opts) assert(opts.bindir == "/installed/pet"); added = name end,
    remove = function(name) removed = name end,
}
assert(not installed())
files["/cache/" .. exe] = true
files["/cache/LICENSE"] = true
files["/cache/README.md"] = true
dirs["/cache/misc"] = true
assert(install() and installed())
assert(dirs["/installed/pet/misc"])
assert(config() and added == "pet")
assert(uninstall() and removed == added)
files["/installed/pet/" .. exe] = nil
assert(not installed(), "directory or documentation alone is not an installation")
local ok, err = pcall(install)
assert(not ok and tostring(err):find("missing extracted file", 1, true))
'''
        _lua(script.replace("WINDOWS", "true" if windows else "false"))


class TestIsolation:
    @pytest.mark.isolation
    def test_no_host_modifications(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        src = (REPO / PKG_FILE).read_text()
        imports = re.findall(r'import\("([^"]+)"\)', src)
        assert all(i.startswith("xim.libxpkg.") or i == "xim.pkgindex.payload" for i in imports)
        assert not re.search(r"\b(?:path\.|is_host\(|os\.host\(|raise\()", src)
        assert not re.search(r"(?:config\.toml|snippet\.toml|\.bashrc|\.zshrc)", src)


class TestIndex:
    @pytest.mark.index
    def test_register_in_temporary_home(self, tmp_path, monkeypatch):
        monkeypatch.setenv("XLINGS_HOME", str(tmp_path))
        for index in ("xim-pkgindex", "xim-pkgindex-local"):
            shutil.copytree(REPO / "libs", tmp_path / "data" / index / "libs")
        assert_xim_add_succeeds(PKG_FILE)
        assert (tmp_path / "data/xim-pkgindex-local/pkgs/p/pet.lua").is_file()


class TestLifecycle:
    @NATIVE
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test(PKG, VERSION), timeout=240)


class TestVerify:
    @NATIVE
    @pytest.mark.verify
    def test_version_help_and_noninteractive_snippets(self, tmp_path):
        home = Path(xlings_home())
        suffix = ".exe" if os.name == "nt" else ""
        bindir = next((home / "subos" / s / "bin" for s in ("current", "default")
                       if (home / "subos" / s / "bin" / ("pet" + suffix)).exists()), None)
        assert bindir is not None, "pet shim is missing"
        assert (bindir / ("fzf" + suffix)).exists(), "declared fzf dependency shim is missing"
        env = dict(os.environ, PET_CONFIG_DIR=str(tmp_path),
                   PATH=str(bindir) + os.pathsep + os.environ.get("PATH", ""))
        snippet = tmp_path / "snippet.toml"
        config = tmp_path / "config.toml"
        snippet.write_text('[[snippets]]\ndescription = "pet-offline-fixture"\ncommand = "printf pet-offline-ok"\noutput = ""\ntags = ["offline"]\n')
        config.write_text('[General]\nsnippetfile = ' + json.dumps(str(snippet))
                          + '\ncolumn = 40\nselectcmd = "fzf --filter=pet-offline-fixture"\n'
                          + 'backend = "gist"\ncolor = false\nformat = "[$description]: $command $tags"\n')
        before = {p: p.read_bytes() for p in (config, snippet)}
        command = [str(bindir / ("pet" + suffix)), "--config", str(config)]
        for args, expected in ((["version"], "pet version " + VERSION),
                               (["--help"], "snippet manager"),
                               (["list", "--oneline"], "printf pet-offline-ok"),
                               (["search"], "printf pet-offline-ok")):
            result = subprocess.run(command + args, env=env, text=True,
                                    capture_output=True, timeout=20)
            assert result.returncode == 0, result.stdout + result.stderr
            assert expected in result.stdout
        assert all(p.read_bytes() == content for p, content in before.items())
