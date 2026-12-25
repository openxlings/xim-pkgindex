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
            ["latest"] = { ref = "0.1.66" },
            ["0.1.66"] = {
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
            ["latest"] = { ref = "0.1.66" },
            ["0.1.66"] = {
                sha256 = { aarch64 = "4479ca0115a580a124a62449809b5b4c3b253f8a47fac0907b09a0394ab80c53" },
            },
        },
        windows = {
            source = {
                GLOBAL = "https://github.com/simewei/openidea-mcpp/releases/download/mcpp-v${version}/OpenIDEA-MCPP-${version}-windows-${arch_alias}-setup.exe",
            },
            deps = { build = { "xim:7zip" } },
            ["latest"] = { ref = "0.1.66" },
            ["0.1.66"] = {
                arch_alias = { x86_64 = "x64", aarch64 = "arm64" },
                sha256 = {
                    aarch64 = "8d7eaba0589d7ef06f66204427a04ec5e61e6c82a23bbe8b39c1455a230a1cd9",
                    x86_64 = "fa5011985b1ecfdd88701f8c000cacf8b679e483bb0b1b88a4db2e904a4865ff",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")
import("xim.pkgindex.shell")
import("xim.pkgindex.winpath")

local app = "OpenIDEA MCPP Edition.app"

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
    if pkginfo.platform() == "macosx" then dir = dir .. "/" .. app .. "/Contents/MacOS" end
    xvm.add("openidea-mcpp", { bindir = dir, alias = "openidea --cli" })
    return true
end

function uninstall()
    xvm.remove("openidea-mcpp")
    return true
end
