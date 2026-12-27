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
log = { warn = function() end }
shell = {
    quote = function(s) return "'" .. tostring(s):gsub("'", "'\\\\''") .. "'" end,
    join = function(argv)
        local out = {}
        for i, a in ipairs(argv) do out[i] = shell.quote(a) end
        return table.concat(out, " ")
    end,
}
local env = { HOME = "/home/tester", XDG_DATA_HOME = "" }
os.getenv = function(k) return env[k] end

for platform, executable in pairs({
    macosx = "OpenIDEA MCPP Edition.app/Contents/MacOS/openidea",
    linux = "openidea", windows = "openidea.exe",
}) do
    local files, dirs, links, runs, created, removed = {}, {}, {}, {}, {}, {}
    local store = "/home/tester/.xlings/data/xpkgs/xim-x-openidea-mcpp/2026.12.27-1"
    pkginfo = { platform = function() return platform end, install_dir = function() return store end }
    local entry = xpm[platform]
    assert(entry.latest.ref == "2026.12.27-1")
    assert(entry["0.1.66"].revision == 1)
    local ver = entry[entry.latest.ref]
    local hashes = ver.sha256
    assert(hashes.aarch64)
    assert((hashes.x86_64 ~= nil) == (platform ~= "macosx"))
    for _, digest in pairs(hashes) do assert(#digest == 64 and digest:match("^%x+$")) end
    payload = { present = function(req)
        return req[1] == executable and req[2]:find("mcpp-ide", 1, true) and req[3]:find("mcppls")
    end }
    assert(installed())

    fs = {
        is_file = function(p)
            if p:find("lsregister", 1, true) then return true end
            return files[p] ~= nil
        end,
        is_dir = function(p) return dirs[p] == true end,
        mkdir = function(p) dirs[p] = true end,
        write = function(p, c) files[p] = c end,
        read = function(p) return files[p] end,
        remove = function(p) files[p] = nil; dirs[p] = nil; links[p] = nil end,
        symlink = function(target, link) links[link] = target end,
    }
    system = {
        run = function(cmd)
            table.insert(runs, cmd)
            if cmd:find("readlink", 1, true) then
                local p = cmd:match("'([^']+)'$")
                return { out = links[p] or "" }
            end
            return { out = "" }
        end,
    }
    shortcut = {
        create = function(opt) created = opt end,
        remove = function(opt) removed = opt end,
    }
    local command, removed_cmd
    xvm = {
        add = function(name, opt)
            command = name
            assert(opt.alias == "openidea --cli")
            assert(opt.bindir == store .. (platform == "macosx" and "/OpenIDEA MCPP Edition.app/Contents/MacOS" or ""))
        end,
        remove = function(name) removed_cmd = name end,
    }

    assert(config() and command == "openidea-mcpp")
    if platform == "macosx" then
        local link = "/home/tester/Applications/OpenIDEA MCPP Edition.app"
        assert(links[link] == store .. "/OpenIDEA MCPP Edition.app")
        local registered = false
        for _, cmd in ipairs(runs) do
            if cmd:find("lsregister", 1, true) and cmd:find("'-f'", 1, true) then registered = true end
        end
        assert(registered)
        assert(uninstall() and removed_cmd == "openidea-mcpp")
        assert(links[link] == nil)

        -- Never overwrite or remove a user-installed app bundle or foreign link.
        dirs[link] = true
        assert(config())
        assert(dirs[link] == true and links[link] == nil)
        assert(uninstall())
        assert(dirs[link] == true)
        dirs[link] = nil

        links[link] = "/other/home/data/xpkgs/xim-x-openidea-mcpp/0.1.66/OpenIDEA MCPP Edition.app"
        assert(config())
        assert(links[link] == "/other/home/data/xpkgs/xim-x-openidea-mcpp/0.1.66/OpenIDEA MCPP Edition.app")
        assert(uninstall())
        assert(links[link] == "/other/home/data/xpkgs/xim-x-openidea-mcpp/0.1.66/OpenIDEA MCPP Edition.app")
    elseif platform == "windows" then
        assert(created.name == "OpenIDEA MCPP Edition")
        assert(created.target == store .. "/openidea.exe")
        assert(uninstall() and removed_cmd == "openidea-mcpp")
        assert(removed.name == "OpenIDEA MCPP Edition")
    elseif platform == "linux" then
        local desktop = "/home/tester/.local/share/applications/openidea-mcpp.desktop"
        local icon = "/home/tester/.local/share/icons/hicolor/scalable/apps/openidea-mcpp.svg"
        assert(files[desktop] and files[desktop]:find("StartupWMClass=openidea", 1, true))
        assert(files[desktop]:find('Exec="' .. store .. '/openidea" %F', 1, true))
        assert(files[desktop]:find("Icon=" .. icon, 1, true))
        assert(files[icon] and files[icon]:find("<svg", 1, true))
        assert(uninstall() and removed_cmd == "openidea-mcpp")
        assert(files[desktop] == nil and files[icon] == nil)

        -- Never overwrite or remove a foreign desktop entry.
        files[desktop] = "[Desktop Entry]\\nName=Custom\\n"
        assert(config())
        assert(files[desktop] == "[Desktop Entry]\\nName=Custom\\n")
        assert(uninstall())
        assert(files[desktop] == "[Desktop Entry]\\nName=Custom\\n")
    end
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
