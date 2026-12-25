"""OpenIDEA MCPP desktop archives and command routing."""
import shutil
import subprocess

import pytest

from tests.lib.assertions import (
    assert_no_bashrc_modification,
    assert_no_direct_path_modification,
    assert_no_exec_xvm,
    assert_required_fields,
    assert_uses_new_api,
    assert_valid_spec,
    assert_valid_type,
    assert_xim_add_succeeds,
)
from tests.lib.xpkg_parser import parse_xpkg

PKG_FILE = "pkgs/o/openidea-mcpp.lua"


@pytest.mark.static
def test_metadata():
    meta = parse_xpkg(PKG_FILE)
    assert_required_fields(meta)
    assert_valid_spec(meta)
    assert_valid_type(meta)
    assert meta.name == "openidea-mcpp"
    assert meta.programs == ["openidea-mcpp"]
    assert set(meta.platforms) == {"linux", "macosx", "windows"}


@pytest.mark.static
def test_desktop_payloads():
    lua = shutil.which("lua") or shutil.which("lua5.4")
    if not lua:
        pytest.skip("Lua unavailable")
    subprocess.run([lua, "-", PKG_FILE], text=True, check=True, input="""
import = function() end
dofile(arg[1])
local xpm = package.xpm
assert(xpm.windows.deps.build[1] == "xim:7zip")
for platform, executable in pairs({
    macosx = "OpenIDEA MCPP Edition.app/Contents/MacOS/openidea",
    linux = "openidea", windows = "openidea.exe",
}) do
    pkginfo = { platform = function() return platform end, install_dir = function() return "/pkg" end }
    local entry = xpm[platform]
    local hashes = entry[entry.latest.ref].sha256
    assert(hashes.aarch64)
    assert((hashes.x86_64 ~= nil) == (platform ~= "macosx"))
    for _, digest in pairs(hashes) do assert(#digest == 64 and digest:match("^%x+$")) end
    payload = { present = function(files)
        return files[1] == executable and files[2]:find("mcpp-ide", 1, true) and files[3]:find("mcppls")
    end }
    assert(installed())
    local command
    xvm = { add = function(name, opt) command = name
        assert(opt.alias == "openidea --cli")
        assert(opt.bindir == "/pkg" .. (platform == "macosx" and "/OpenIDEA MCPP Edition.app/Contents/MacOS" or ""))
    end }
    assert(config() and command == "openidea-mcpp")
end
""")


@pytest.mark.isolation
def test_subos_boundaries():
    assert_no_exec_xvm(PKG_FILE)
    assert_no_bashrc_modification(PKG_FILE)
    assert_no_direct_path_modification(PKG_FILE)
    assert_uses_new_api(PKG_FILE)


@pytest.mark.index
def test_index_registration():
    assert_xim_add_succeeds(PKG_FILE)
