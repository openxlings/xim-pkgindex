"""Static and isolation contract for the standalone Pulumi CLI package."""
import shutil
import subprocess

import pytest

from tests.lib.assertions import (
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

PKG_FILE = "pkgs/p/pulumi.lua"
VERSION = "3.278.0"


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
    ).stdout


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_package_metadata(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_valid_xvm_node_kinds(meta)
        assert_no_typos(PKG_FILE)

    @pytest.mark.static
    def test_official_cli_assets_hashes_and_executable(self, meta):
        assert set(meta.platforms.keys()) == {"linux", "macosx", "windows"}
        _run_lua(
            '''
import = function() end
dofile(arg[1])
local version = arg[2]
assert(package.programs and #package.programs == 1 and package.programs[1] == "pulumi")
assert(package.archs[1] == "x86_64" and package.archs[2] == "aarch64")
local expected = {
    linux = { x86_64 = "bc1b25c6ae82793ba1f0b890b2a6c0d380652694e42e8a2556736071eda9f583",
              aarch64 = "35de8596e629caf1556ac7560cdbd5b09a07a096dda0e0dd035d09bb5a3287cb" },
    macosx = { x86_64 = "2130033223f138d79a4d3ea6d7d9c33b2500e77b59b2e153f2aaa49b0908f446",
               aarch64 = "cf1c6c0089364a6516ca8a49dc0c3f6b4337f0e634309a2864396e3c6036c591" },
    windows = { x86_64 = "e8fab3d2f8d1501524d0ef8fcfc7aaa5ea9e5ef35d4ecf6f7b17a43980ed8bb5",
                aarch64 = "6656e114bbea7584d1740dde279920bca39654389fdea498df7733a999cc6262" },
}
for _, platform in ipairs({"linux", "macosx", "windows"}) do
    local section = assert(package.xpm[platform])
    assert(section.latest.ref == version)
    assert(section.source:find("github.com/pulumi/pulumi/releases/download/v${version}/", 1, true))
    local entry = assert(section[version])
    assert(entry.arch_alias.x86_64 == "x64" and entry.arch_alias.aarch64 == "arm64")
    for _, arch in ipairs({"x86_64", "aarch64"}) do
        assert(entry.sha256[arch] == expected[platform][arch], platform .. "/" .. arch .. " official checksum mismatch")
    end
end
assert(package.xpm.linux.source:find("linux%-${arch_alias}%.tar%.gz"))
assert(package.xpm.macosx.source:find("darwin%-${arch_alias}%.tar%.gz"))
assert(package.xpm.windows.source:find("windows%-${arch_alias}%.zip"))
''',
            PKG_FILE,
            VERSION,
        )

    @pytest.mark.static
    def test_archive_install_only_requires_cli(self):
        _run_lua(
            '''
import = function() end
payload = {
    unpack = function(opts)
        assert(opts.strip == 1)
        assert(#opts.extracted == 1 and opts.extracted[1] == "pulumi")
    end,
    require = function(files)
        assert(#files == 1 and files[1] == "pulumi")
    end,
    present = function(files)
        assert(#files == 1 and files[1] == "pulumi")
        return true
    end,
}
pkginfo = {
    version = function() return "3.278.0" end,
    install_file = function() return "/tmp/pulumi.tar.gz" end,
    install_dir = function() return "/tmp/pulumi" end,
}
xvm = { add = function(name, opts) assert(name == "pulumi" and opts.bindir) end,
        remove = function(name) assert(name == "pulumi") end }
dofile(arg[1])
assert(installed())
assert(install())
assert(config())
assert(uninstall())
''',
            PKG_FILE,
        )

    @pytest.mark.static
    def test_xim_index_registration(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestIsolation:
    @pytest.mark.isolation
    @pytest.mark.parametrize("assertion", [
        assert_no_exec_xvm,
        assert_no_bashrc_modification,
        assert_no_direct_path_modification,
        assert_uses_new_api,
        assert_no_direct_pkg_manager,
    ])
    def test_isolation_contract(self, assertion):
        assertion(PKG_FILE)
