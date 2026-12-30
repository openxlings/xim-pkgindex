package = {
    spec = "2",
    name = "sniffnet",
    description = "Comfortably monitor your Internet traffic with a graphical network analyzer",
    homepage = "https://sniffnet.app",
    repo = "https://github.com/GyulyVGC/sniffnet",
    docs = "https://sniffnet.app/wiki/",
    licenses = {"Apache-2.0", "MIT"},

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"network", "tools"},
    keywords = {"sniffnet", "network", "traffic", "packet-capture", "gui"},
    programs = {"sniffnet"},
    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/GyulyVGC/sniffnet/releases",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            x86_64 = "https://github.com/GyulyVGC/sniffnet/releases/download/${tag}/Sniffnet_LinuxAppImage_amd64.AppImage",
                            aarch64 = "https://github.com/GyulyVGC/sniffnet/releases/download/${tag}/Sniffnet_LinuxAppImage_arm64.AppImage",
                        },
                    },
                },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/GyulyVGC/sniffnet/releases/download/v${version}/Sniffnet_LinuxAppImage_${arch_alias}.AppImage",
            ["latest"] = { ref = "1.6.0" },
            ["1.6.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "0d03ede587bd60f8d1aa84b007476aa8c88e63dd65c9e437fd70ab6ebc494d65",
                    aarch64 = "d1ca793773cc17e55f935b17e8803e4cbe93156b5338b3efca8c8e1413abbb4e",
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
    return os.isfile(dir .. "/sniffnet.AppImage")
        and os.isfile(dir .. "/bin/sniffnet")
end

function install()
    local archive, dir = pkginfo.install_file(), pkginfo.install_dir()
    os.mkdir(dir .. "/bin")
    -- Preserve the upstream AppRun entry point and bundled capture libraries.
    -- Extract-and-run avoids FUSE; upstream still needs native desktop/ALSA libraries.
    os.cp(archive, dir .. "/sniffnet.AppImage")
    local launcher = assert(io.open(dir .. "/bin/sniffnet", "w"))
    assert(launcher:write("#!/bin/sh\nexec ", quote(dir .. "/sniffnet.AppImage"),
        " --appimage-extract-and-run \"$@\"\n"))
    assert(launcher:close())
    fs.chmod(dir .. "/sniffnet.AppImage", "0755")
    fs.chmod(dir .. "/bin/sniffnet", "0755")
    assert(os.isfile(dir .. "/sniffnet.AppImage"), "sniffnet: missing upstream AppImage")
    assert(os.isfile(dir .. "/bin/sniffnet"), "sniffnet: missing executable launcher")
    return true
end

function config()
    xvm.add("sniffnet", { bindir = pkginfo.install_dir() .. "/bin" })
    -- Upstream requires administrator privileges for AppImage live capture.
    -- Do not grant capabilities, elevate privileges, or alter system policy.
    log.info("Sniffnet requires native Linux runtime libraries: libpcap, ALSA, fontconfig, and GTK 3; see https://sniffnet.app/wiki/required-dependencies/")
    log.info("Sniffnet live capture requires administrator privileges; see https://sniffnet.app/wiki/required-dependencies/")
    return true
end

function uninstall()
    xvm.remove("sniffnet")
    return true
end
