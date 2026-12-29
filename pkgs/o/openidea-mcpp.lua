-- Tauri uses Apple's system WebKit or the Windows WebView2 Runtime.
-- Extract the Windows payload directly so the installer never changes the host.
-- graphics-ok: WebKitGTK 4.1 is supplied by the Linux desktop, including its
-- web processes and GL drivers. Keep the host loader for the whole GTK stack.
package = {
    spec = "2",
    name = "openidea-mcpp",
    description = "OpenIDEA MCPP Edition, a C++ IDE for MCPP projects",
    type = "package",
    licenses = {"Apache-2.0"},
    repo = "https://github.com/simewei/openidea-mcpp",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    programs = {"openidea-mcpp"},
    xvm_enable = true,
    xpm = {
        linux = {
            source = {
                GLOBAL = "https://github.com/simewei/openidea-mcpp/releases/download/mcpp-v${version}/OpenIDEA-MCPP-${version}-linux-${arch}.tar.gz",
            },
            ["latest"] = { ref = "2026.12.27-1" },
            ["2026.12.27-1"] = {
                sha256 = {
                    x86_64 = "4e657a49b78d9599698ed5bb0a8cbbe405a2384266e10544d4587ec3b4a7f7fc",
                    aarch64 = "1a6a5caa27db4683852d2efa7d3b5dca16004d18af15453312137e58db1a1e6c",
                },
            },
            ["0.1.66"] = {
                revision = 1,
                sha256 = {
                    x86_64 = "4e449edaa66978e44e93983bca2f865ef4b39340f2c3ed3081ce3f84743da86e",
                    aarch64 = "87ae8c97d1c50b2647d2c3a7e7dd460985c80d751a5a3e10bec8fee93962ac6a",
                },
            },
        },
        macosx = {
            source = {
                GLOBAL = "https://github.com/simewei/openidea-mcpp/releases/download/mcpp-v${version}/OpenIDEA-MCPP-${version}-macos-aarch64.dmg",
            },
            ["latest"] = { ref = "2026.12.27-1" },
            ["2026.12.27-1"] = {
                sha256 = { aarch64 = "70410ae758417935604c07aebc3e59be428bcafdb1dd9d7299b440646a6e8ab2" },
            },
            ["0.1.66"] = {
                revision = 1,
                sha256 = { aarch64 = "4479ca0115a580a124a62449809b5b4c3b253f8a47fac0907b09a0394ab80c53" },
            },
        },
        windows = {
            source = {
                GLOBAL = "https://github.com/simewei/openidea-mcpp/releases/download/mcpp-v${version}/OpenIDEA-MCPP-${version}-windows-${arch_alias}-setup.exe",
            },
            deps = { build = { "xim:7zip" } },
            ["latest"] = { ref = "2026.12.27-1" },
            ["2026.12.27-1"] = {
                arch_alias = { x86_64 = "x64", aarch64 = "arm64" },
                sha256 = {
                    aarch64 = "ffdcf1568f659daa8d0a0fdc3ca0e845e54df9614189efab354f5e570f26dc0c",
                    x86_64 = "3aa806303b1ef246c0e0d1d69260b3e3b60876682f77b375ace891ddf7a1979f",
                },
            },
            ["0.1.66"] = {
                revision = 1,
                arch_alias = { x86_64 = "x64", aarch64 = "arm64" },
                sha256 = {
                    aarch64 = "8d7eaba0589d7ef06f66204427a04ec5e61e6c82a23bbe8b39c1455a230a1cd9",
                    x86_64 = "fa5011985b1ecfdd88701f8c000cacf8b679e483bb0b1b88a4db2e904a4865ff",
                },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.log")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.system")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")
import("xim.pkgindex.shell")
import("xim.pkgindex.shortcut")
import("xim.pkgindex.winpath")

local app_name = "OpenIDEA MCPP Edition"
local app = app_name .. ".app"
local LSREGISTER = "/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"
local DESKTOP_MARKER = "# Managed by xlings openidea-mcpp"
local ICON_MARKER = "<!-- xlings:openidea-mcpp -->"

-- Official Apache-2.0 Linux icon from simewei/openidea-mcpp (src-tauri/icons/source/openidea-linux.svg),
-- used when the Linux tarball does not ship a standalone icon file.
local LINUX_ICON_SVG = [[<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 512 512" role="img" aria-label="OpenIDEA MCPP Edition">
<!-- xlings:openidea-mcpp -->
<g transform="translate(-10 -10) scale(1.0390625)"><svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512" role="img" aria-label="OpenIDEA MCPP Edition">
  <defs>
    <rect id="plate" x="34" y="34" width="444" height="444" rx="100"/>
  </defs>
  <use href="#plate" fill="#3D424E"/>
  <use href="#plate" transform="translate(256 256) scale(.986) translate(-256 -256)" fill="#292D36"/>
  <g id="mark">
    <rect x="58" y="184" width="16" height="144" rx="8" fill="#3B76EB"/>
    <rect x="98" y="72" width="342" height="368" rx="62" fill="#131519"/>
    <path fill="#F3F4F6" d="M132 278V156H164L193 218L222 156H254V278H226V202L201 254H185L160 202V278Z"/>
    <g fill="#5C94FF">
      <rect x="295" y="188" width="16" height="58" rx="2"/>
      <rect x="274" y="209" width="58" height="16" rx="2"/>
      <rect x="369" y="188" width="16" height="58" rx="2"/>
      <rect x="348" y="209" width="58" height="16" rx="2"/>
    </g>
    <rect x="132" y="332" width="122" height="24" rx="4" fill="#F3F4F6"/>
  </g>
</svg></g>
</svg>
]]

local function norm_path(p)
    return (tostring(p or ""):gsub("\\", "/"):gsub("/+$", ""))
end

local function store_root(dir)
    return norm_path(dir):match("^(.*)/[^/]+/[^/]+$")
end

local function owned_in_store(candidate, dir)
    if not candidate or candidate == "" then return false end
    local norm_cand = norm_path(candidate)
    local norm_dir = norm_path(dir)
    if norm_cand == norm_dir or norm_cand:sub(1, #norm_dir + 1) == norm_dir .. "/" then
        return true
    end
    local root = store_root(norm_dir)
    return root ~= nil and norm_cand:sub(1, #root + 1) == root .. "/"
end

local function read_symlink(link)
    local readlink = pkginfo.platform() == "macosx" and "/usr/bin/readlink" or "readlink"
    local res = system.run(shell.join({readlink, link}))
    return ((res and res.out) or ""):gsub("[\r\n]+$", "")
end

local function config_macos_app(dir)
    local ok, err = pcall(function()
        local home = os.getenv("HOME")
        if not home or home == "" then
            log.warn("openidea-mcpp: HOME is not set, skipping ~/Applications entry")
            return
        end
        local apps_dir = norm_path(home) .. "/Applications"
        local link = apps_dir .. "/" .. app
        local target = norm_path(dir) .. "/" .. app
        local existing = read_symlink(link)
        if existing ~= "" then
            if not owned_in_store(existing, dir) then
                log.warn("openidea-mcpp: keeping existing symlink %s -> %s", link, existing)
                return
            end
            if norm_path(existing) ~= target then
                fs.remove(link)
                fs.symlink(target, link)
            end
        elseif fs.is_dir(link) or fs.is_file(link) then
            log.warn("openidea-mcpp: keeping existing app at %s", link)
            return
        else
            fs.mkdir(apps_dir)
            fs.symlink(target, link)
        end
        if fs.is_file(LSREGISTER) then
            system.run(shell.join({LSREGISTER, "-f", target}))
        end
    end)
    if not ok then
        log.warn("openidea-mcpp: failed to register ~/Applications entry: %s", tostring(err))
    end
end

local function remove_macos_app(dir)
    local ok, err = pcall(function()
        local home = os.getenv("HOME")
        if not home or home == "" then return end
        local link = norm_path(home) .. "/Applications/" .. app
        local target = norm_path(dir) .. "/" .. app
        if norm_path(read_symlink(link)) == target then
            fs.remove(link)
            if fs.is_file(LSREGISTER) then
                system.run(shell.join({LSREGISTER, "-u", target}))
            end
        end
    end)
    if not ok then
        log.warn("openidea-mcpp: failed to remove ~/Applications entry: %s", tostring(err))
    end
end

local function linux_data_home()
    local xdg = os.getenv("XDG_DATA_HOME")
    if xdg and xdg ~= "" then return norm_path(xdg) end
    local home = os.getenv("HOME")
    if home and home ~= "" then return norm_path(home) .. "/.local/share" end
    return nil
end

local function desktop_exec(exe)
    return '"' .. exe:gsub('([\\"`$])', '\\%1'):gsub('%%', '%%%%') .. '"'
end

local function linux_desktop_paths()
    local data_home = linux_data_home()
    if not data_home then return nil end
    return data_home .. "/applications/openidea-mcpp.desktop",
           data_home .. "/icons/hicolor/scalable/apps/openidea-mcpp.svg"
end

local function packaged_linux_icon(dir)
    local base = norm_path(dir)
    for _, rel in ipairs({
        "share/icons/hicolor/scalable/apps/openidea-mcpp.svg",
        "openidea-mcpp.svg",
        "icon.png",
    }) do
        local candidate = base .. "/" .. rel
        if fs.is_file(candidate) then return candidate end
    end
    return nil
end

local function config_linux_desktop(dir)
    local ok, err = pcall(function()
        local desktop_file, icon_file = linux_desktop_paths()
        if not desktop_file then
            log.warn("openidea-mcpp: HOME/XDG_DATA_HOME is not set, skipping desktop entry")
            return
        end
        local base = norm_path(dir)
        if fs.is_file(desktop_file) then
            local prev = fs.read(desktop_file) or ""
            local prev_dir = prev:match("\n# xlings%-install%-dir: ([^\r\n]+)")
            if not prev:find(DESKTOP_MARKER, 1, true) or not owned_in_store(prev_dir, base) then
                log.warn("openidea-mcpp: keeping existing desktop entry at %s", desktop_file)
                return
            end
        end
        local icon = packaged_linux_icon(base)
        if not icon then
            icon = icon_file
            local can_write = not fs.is_file(icon_file)
                or (fs.read(icon_file) or ""):find(ICON_MARKER, 1, true) ~= nil
            if can_write then
                fs.mkdir(icon_file:match("^(.*)/[^/]+$"))
                fs.write(icon_file, LINUX_ICON_SVG)
            end
        end
        local exec_cmd = desktop_exec(base .. "/openidea")
        local content = table.concat({
            DESKTOP_MARKER,
            "# xlings-install-dir: " .. base,
            "[Desktop Entry]",
            "Type=Application",
            "Name=" .. app_name,
            "Comment=" .. package.description,
            "Exec=" .. exec_cmd .. " %F",
            "Icon=" .. icon,
            "Terminal=false",
            "Categories=Development;IDE;",
            "StartupWMClass=openidea",
            "Actions=new-window;",
            "",
            "[Desktop Action new-window]",
            "Name=New Window",
            "Name[zh]=新建窗口",
            "Exec=" .. exec_cmd .. " --new-window",
            "",
        }, "\n")
        fs.mkdir(desktop_file:match("^(.*)/[^/]+$"))
        fs.write(desktop_file, content)
    end)
    if not ok then
        log.warn("openidea-mcpp: failed to write desktop entry: %s", tostring(err))
    end
end

local function remove_linux_desktop(dir)
    local ok, err = pcall(function()
        local desktop_file, icon_file = linux_desktop_paths()
        if not desktop_file or not fs.is_file(desktop_file) then return end
        local prev = fs.read(desktop_file) or ""
        local prev_dir = prev:match("\n# xlings%-install%-dir: ([^\r\n]+)")
        if prev:find(DESKTOP_MARKER, 1, true) and norm_path(prev_dir) == norm_path(dir) then
            fs.remove(desktop_file)
            if fs.is_file(icon_file) and (fs.read(icon_file) or ""):find(ICON_MARKER, 1, true) then
                fs.remove(icon_file)
            end
        end
    end)
    if not ok then
        log.warn("openidea-mcpp: failed to remove desktop entry: %s", tostring(err))
    end
end

local function required_files()
    if pkginfo.platform() == "windows" then
        return {"openidea.exe", "mcpp/backend/bin/mcpp-ide.exe", "mcpp/bin/mcppls.exe"}
    end
    if pkginfo.platform() == "linux" then
        return {"openidea", "mcpp/bin/mcpp-ide", "mcpp/bin/mcppls"}
    end
    local resources = app .. "/Contents/Resources/mcpp/"
    return {app .. "/Contents/MacOS/openidea", resources .. "backend/bin/mcpp-ide", resources .. "bin/mcppls"}
end

function installed()
    return payload.present(required_files())
end

function install()
    local dir, archive = pkginfo.install_dir(), pkginfo.install_file()
    if pkginfo.platform() == "linux" then
        payload.unpack({ extracted = "openidea-mcpp" })
    elseif pkginfo.platform() == "windows" then
        os.mkdir(dir)
        local dep = pkginfo.build_dep("7zip")
        shell.exec({winpath.native(dep.path) .. "\\7z.exe", "x", "-y", winpath.native(archive),
            "-o" .. winpath.native(dir), "openidea.exe", "mcpp"})
    else
        os.mkdir(dir)
        local mount = dir .. "/.mount"
        os.mkdir(mount)
        shell.exec({"/usr/bin/hdiutil", "attach", "-readonly", "-nobrowse", "-mountpoint", mount, archive})
        local ok, err = pcall(shell.exec, {"/usr/bin/ditto", mount .. "/" .. app, dir .. "/" .. app})
        shell.exec({"/usr/bin/hdiutil", "detach", mount})
        os.tryrm(mount)
        if not ok then error(err) end
    end
    return payload.require(required_files())
end

function config()
    local dir = pkginfo.install_dir()
    local bindir = dir
    if pkginfo.platform() == "macosx" then bindir = dir .. "/" .. app .. "/Contents/MacOS" end
    xvm.add("openidea-mcpp", { bindir = bindir, alias = "openidea --cli" })
    if pkginfo.platform() == "macosx" then
        config_macos_app(dir)
    elseif pkginfo.platform() == "windows" then
        shortcut.create({
            name = app_name,
            target = dir .. "/openidea.exe",
            description = package.description,
        })
    elseif pkginfo.platform() == "linux" then
        config_linux_desktop(dir)
    end
    return true
end

function uninstall()
    local dir = pkginfo.install_dir()
    if pkginfo.platform() == "macosx" then
        remove_macos_app(dir)
    elseif pkginfo.platform() == "windows" then
        shortcut.remove({ name = app_name })
    elseif pkginfo.platform() == "linux" then
        remove_linux_desktop(dir)
    end
    xvm.remove("openidea-mcpp")
    return true
end
