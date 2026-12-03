"""DBeaver portable resources, complete runtime payload and isolated routing."""
from pathlib import Path
import re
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

PKG_FILE = "pkgs/d/dbeaver.lua"


def run_lua(script, *args):
    lua = shutil.which("lua") or shutil.which("lua5.4")
    if not lua:
        pytest.skip("Lua interpreter is unavailable")
    result = subprocess.run(
        [lua, "-", PKG_FILE, *map(str, args)], input=script,
        text=True, capture_output=True,
    )
    assert result.returncode == 0, result.stderr
    return result.stdout


@pytest.mark.static
def test_metadata():
    meta = parse_xpkg(PKG_FILE)
    assert_required_fields(meta)
    assert_valid_spec(meta)
    assert_valid_type(meta)
    assert meta.name == "dbeaver"
    assert meta.programs == ["dbeaver"]
    assert set(meta.platforms) == {"linux", "windows", "macosx"}
    assert meta.has_installed and meta.has_config and meta.has_uninstall


@pytest.mark.static
def test_official_portable_resource_matrix():
    run_lua('''
import = function() end
dofile(arg[1])
assert(package.spec == "2")
assert(package.licenses[1] == "Apache-2.0")
for _, platform in ipairs({"linux", "windows", "macosx"}) do
    local p = package.xpm[platform]
    local version = p.latest.ref
    local hashes = assert(p[version].sha256)
    local osname = platform == "macosx" and "macos" or platform
    local ext = platform == "linux" and "tar.gz" or (platform == "windows" and "zip" or "dmg")
    assert(p.source.GLOBAL == "https://github.com/dbeaver/dbeaver/releases/download/${version}/dbeaver-ce-${version}-" .. osname .. "-${arch}." .. ext)
    assert(p.source.CN == nil, "no unverified mirror")
    assert(hashes.x86_64 and #hashes.x86_64 == 64 and hashes.x86_64:match("^%x+$"))
    if platform == "windows" then
        assert(hashes.aarch64 == nil, "26.3.0 Windows ARM64 bundles an unpatched Java runtime")
    else
        assert(hashes.aarch64 and #hashes.aarch64 == 64 and hashes.aarch64:match("^%x+$"))
    end
end
''')


@pytest.mark.isolation
def test_subos_boundaries():
    assert_no_exec_xvm(PKG_FILE)
    assert_no_bashrc_modification(PKG_FILE)
    assert_no_direct_path_modification(PKG_FILE)
    assert_uses_new_api(PKG_FILE)
    source = Path(PKG_FILE).read_text()
    assert set(re.findall(r'import\("([^\"]+)"\)', source)) <= {
        "xim.libxpkg.pkginfo", "xim.libxpkg.system", "xim.libxpkg.xvm",
        "xim.pkgindex.payload",
    }
    assert not re.search(r'\b(?:path\.|is_host\(|os\.host\(|raise\()', source)
    assert not re.search(r'(?i)\b(?:sudo|msiexec|regsvr32|xdg-desktop-menu|update-desktop-database)\b', source)


@pytest.mark.static
@pytest.mark.parametrize("platform", ["linux", "windows", "macosx"])
def test_installed_requires_launcher_plugins_configuration_and_java(tmp_path, platform):
    root = "DBeaver.app/Contents/Eclipse/" if platform == "macosx" else ""
    executable = {
        "linux": "dbeaver", "windows": "dbeaver.exe",
        "macosx": "DBeaver.app/Contents/MacOS/dbeaver",
    }[platform]
    java, jvm = {
        "linux": ("jre/bin/java", "jre/lib/server/libjvm.so"),
        "windows": ("jre/bin/java.exe", "jre/bin/server/jvm.dll"),
        "macosx": ("jre/Contents/Home/bin/java", "jre/Contents/Home/lib/server/libjvm.dylib"),
    }[platform]
    files = [
        executable, root + "dbeaver.ini", root + java, root + jvm,
        root + "configuration/config.ini",
        root + "configuration/org.eclipse.equinox.simpleconfigurator/bundles.info",
        root + "plugins/org.jkiss.dbeaver.launcher_1.0.66.202611300918.jar",
    ]
    for name in files:
        path = tmp_path / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(b"payload")
    run_lua('''
import = function() end
dofile(arg[1])
pkginfo = {
    install_dir = function() return arg[2] end,
    install_file = function() return "/input/dbeaver.tar.gz" end,
    name = function() return "dbeaver" end,
}
os.isfile = function(path)
    local file = io.open(path, "rb")
    if not file then return false end
    file:close()
    return true
end
os.isdir = function(path) return arg[3] == "macosx" and path == arg[2] .. "/DBeaver.app" end
payload = dofile("libs/payload.lua")
payload.unpack = function() end
assert(installed())
for i = 4, #arg do
    local path = arg[2] .. "/" .. arg[i]
    assert(os.rename(path, path .. ".missing"))
    assert(not installed(), "accepted missing " .. arg[i])
    local ok, err = pcall(install)
    assert(not ok and tostring(err):find(arg[i], 1, true), "install did not identify missing " .. arg[i])
    assert(os.rename(path .. ".missing", path))
end
''', tmp_path, platform, *files)


@pytest.mark.static
@pytest.mark.parametrize("platform", ["linux", "windows", "macosx"])
def test_config_routes_real_launcher_and_uninstall_removes_it(platform):
    run_lua('''
import = function() end
dofile(arg[1])
pkginfo = { install_dir = function() return "/pkg" end }
os.isdir = function(path) return arg[2] == "macosx" and path == "/pkg/DBeaver.app" end
local added, removed = 0, 0
xvm = {
    add = function(name, opt)
        assert(name == "dbeaver")
        assert(opt.bindir == (arg[2] == "macosx" and "/pkg/DBeaver.app/Contents/MacOS" or "/pkg"))
        assert(opt.alias == nil)
        added = added + 1
    end,
    remove = function(name) assert(name == "dbeaver"); removed = removed + 1 end,
}
assert(config())
assert(added == 1)
assert(uninstall())
assert(removed == 1)
''', platform)


@pytest.mark.index
def test_index_registration():
    assert_xim_add_succeeds(PKG_FILE)
