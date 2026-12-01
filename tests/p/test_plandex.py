"""Plandex CLI metadata, payload, registration and isolation contracts."""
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
    assert_xim_add_succeeds,
)
from tests.lib.xpkg_parser import parse_xpkg

PKG_FILE = "pkgs/p/plandex.lua"
ROOT = Path(__file__).resolve().parents[2]


def run_lua(script):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter required for recipe contract tests")
    subprocess.run(
        [lua, "-", PKG_FILE], input=script, text=True,
        cwd=ROOT, capture_output=True, check=True, timeout=10,
    )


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
        assert meta.programs == ["plandex"]
        assert set(meta.platforms) == {"linux", "macosx"}

    @pytest.mark.static
    def test_official_resources(self):
        run_lua('''
import = function() end
assert(loadfile(arg[1]))()
assert(package.xvm_enable)
assert(#package.archs == 2 and package.archs[1] == "x86_64" and package.archs[2] == "aarch64")
assert(not package.extensions, "cli/ tags require manual maintenance until updater supports them")
local expected = {
    linux = {
        x86_64 = "2094c11700bef5dc87369214d3da6d9a8a76c1d2e51459045f0c8268fdaeabc9",
        aarch64 = "5539441719cd8dc34f7209e5a04051540e748ff97d0d85b1cf79035b6cef7920",
    },
    macosx = {
        x86_64 = "4ce02e7b74246b30d979e9ee4502866104a40d559dd17c3c29e80e993b3d9df5",
        aarch64 = "1fd4ee494e5ad9bfd19d1cea6e7cbce971500f7bec93aef826f6e09dde9e70e5",
    },
}
for platform, hashes in pairs(expected) do
    local p = assert(package.xpm[platform])
    assert(p.latest.ref == "2.2.1")
    local entry = assert(p["2.2.1"])
    assert(entry.arch_alias.x86_64 == "amd64" and entry.arch_alias.aarch64 == "arm64")
    for arch, hash in pairs(hashes) do
        assert(entry.sha256[arch] == hash)
        local upstream_os = platform == "macosx" and "darwin" or "linux"
        local resolved = p.source:gsub("%${version}", "2.2.1"):gsub("%${arch_alias}", entry.arch_alias[arch])
        assert(resolved == "https://github.com/plandex-ai/plandex/releases/download/cli/v2.2.1/plandex_2.2.1_" .. upstream_os .. "_" .. entry.arch_alias[arch] .. ".tar.gz")
    end
end
assert(not package.xpm.windows)
''')

    @pytest.mark.static
    def test_payload_and_routing_hooks(self):
        run_lua('''
import = function() end
assert(loadfile(arg[1]))()
local present = false
pkginfo = { install_dir = function() return "/install" end,
            install_file = function() return "/download/plandex.tar.gz" end }
payload = {
    present = function(files) assert(#files == 1 and files[1] == "plandex"); return present end,
    require = function(files) assert(#files == 1 and files[1] == "plandex"); assert(present) end,
}
assert(not installed())
os.isfile = function(file) return file == "/download/plandex" end
os.tryrm = function(dir) assert(dir == "/install") end
fs = { mkdir_p = function(dir) assert(dir == "/install") end }
os.mv = function(src, dst)
    assert(src == "/download/plandex" and dst == "/install/plandex")
    present = true
end
assert(install() and installed())
os.isfile = function() return false end
local ok, err = pcall(install)
assert(not ok and tostring(err):find("extracted CLI missing", 1, true))
xvm = {
    add = function(name, opt) assert(name == "plandex" and opt.bindir == "/install") end,
    remove = function(name) assert(name == "plandex") end,
}
assert(config() and uninstall())
''')


class TestIndex:
    @pytest.mark.index
    def test_registration(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestIsolation:
    @pytest.mark.isolation
    def test_no_host_mutations(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        src = (ROOT / PKG_FILE).read_text()
        assert set(re.findall(r'import\("([^"]+)"\)', src)) == {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.xvm",
            "xim.pkgindex.payload",
        }
        assert not re.search(r'\b(?:path\.|is_host\(|os\.host\(|raise\(|os\.exec\(|system\.exec\()', src)
