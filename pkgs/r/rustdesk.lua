package = {
    spec = "2",
    name = "rustdesk",
    description = "RustDesk remote desktop client for the current Linux user session",
    homepage = "https://rustdesk.com/",
    repo = "https://github.com/rustdesk/rustdesk",
    docs = "https://rustdesk.com/docs/en/client/linux/",
    licenses = {"AGPL-3.0"},

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"network", "tools"},
    keywords = {"rustdesk", "remote-desktop", "remote-access"},
    programs = {"rustdesk"},
    xvm_enable = true,

    xpm = {
        linux = {
            source = "https://github.com/rustdesk/rustdesk/releases/download/${version}/rustdesk-${version}-${arch}.AppImage",
            ["latest"] = { ref = "1.5.3" },
            ["1.5.3"] = {
                sha256 = {
                    x86_64 = "ff7fff208fed218fc9f895457a36cc2dd31fefbfae0461a27b54f3d391204506",
                    aarch64 = "924c8dee36cbd7873ba222979ea1e3274c5537c382321504edf1be824e7cde37",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.libxpkg.system")
import("xim.libxpkg.log")
import("xim.libxpkg.fs")

local function quote(value)
    return "'" .. value:gsub("'", "'\\''") .. "'"
end

function installed()
    local dir = pkginfo.install_dir()
    return os.isfile(dir .. "/rustdesk.AppImage")
        and os.isfile(dir .. "/bin/rustdesk")
end

function install()
    local archive, dir = pkginfo.install_file(), pkginfo.install_dir()
    os.tryrm(dir)
    os.mkdir(dir .. "/bin")
    os.cp(archive, dir .. "/rustdesk.AppImage")

    local launcher = assert(io.open(dir .. "/bin/rustdesk", "w"))
    assert(launcher:write("#!/bin/sh\nexec ", quote(dir .. "/rustdesk.AppImage"),
        " --appimage-extract-and-run \"$@\"\n"))
    assert(launcher:close())
    fs.chmod(dir .. "/rustdesk.AppImage", "0755")
    fs.chmod(dir .. "/bin/rustdesk", "0755")

    assert(installed(), "rustdesk: missing AppImage or launcher")
    return true
end

function config()
    xvm.add("rustdesk", { bindir = pkginfo.install_dir() .. "/bin" })
    log.info("RustDesk runs as the current user; this package does not install a service or change host permissions. Login-screen and unattended access require separate host setup.")
    return true
end

function uninstall()
    xvm.remove("rustdesk")
    return true
end
