-- Ludusavi's v0.31.0 release archives contain one flat executable each.
-- Verified payload targets: Linux x86_64, macOS arm64, and Windows x86_64.
-- SHA256 values below match the official GitHub Releases API asset digests.

package = {
    spec = "2",
    name = "ludusavi",
    description = "Back up and restore video game saves",
    homepage = "https://github.com/mtkennerly/ludusavi",
    authors = {"Matthew Kennerly"},
    maintainers = {"mtkennerly"},
    licenses = {"MIT"},
    repo = "https://github.com/mtkennerly/ludusavi",
    docs = "https://github.com/mtkennerly/ludusavi#readme",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"games", "backup", "tools"},
    keywords = {"ludusavi", "game-saves", "backup", "restore"},
    programs = {"ludusavi"},
    xvm_enable = true,
    ci = { mirror = true },

    extensions = {
        autoupdate = {
            source = "https://github.com/mtkennerly/ludusavi/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/mtkennerly/ludusavi/releases/download/${tag}/ludusavi-${tag}-linux.tar.gz",
                        },
                        macosx = {
                            aarch64 = "https://github.com/mtkennerly/ludusavi/releases/download/${tag}/ludusavi-${tag}-mac.tar.gz",
                        },
                        windows = {
                            x86_64 = "https://github.com/mtkennerly/ludusavi/releases/download/${tag}/ludusavi-${tag}-win64.zip",
                        },
                    },
                },
            },
        },
    },

    xpm = {
        linux = {
            deps = {"xim:gtk3", "xim:gcc-runtime"},
            ["latest"] = { ref = "0.31.0" },
            ["0.31.0"] = {
                x86_64 = {
                    url = "https://github.com/mtkennerly/ludusavi/releases/download/v0.31.0/ludusavi-v0.31.0-linux.tar.gz",
                    sha256 = "7322ff45d41eae7ae064a80d8c9ecccc5b8fb6fc090a603a66369cd4b054068d",
                },
            },
        },
        macosx = {
            ["latest"] = { ref = "0.31.0" },
            ["0.31.0"] = {
                aarch64 = {
                    url = "https://github.com/mtkennerly/ludusavi/releases/download/v0.31.0/ludusavi-v0.31.0-mac.tar.gz",
                    sha256 = "5787e64d4c795180ab485535cae0b0ef6ee14d4fbe3813797a86913a37cc47f1",
                },
            },
        },
        windows = {
            ["latest"] = { ref = "0.31.0" },
            ["0.31.0"] = {
                x86_64 = {
                    url = "https://github.com/mtkennerly/ludusavi/releases/download/v0.31.0/ludusavi-v0.31.0-win64.zip",
                    sha256 = "f47a8ad8c708f01d2eb124704973beffab205e292f5287a10fc4a101f8d68706",
                },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")
import("xim.pkgindex.shell")

local function executable()
    local archive = tostring(pkginfo.install_file() or "")
    return archive:match("%.zip$") and "ludusavi.exe" or "ludusavi"
end

function installed()
    return payload.present({ executable() })
end

function install()
    local archive = tostring(pkginfo.install_file() or "")
    local dir = pkginfo.install_dir()
    local exe = executable()

    if exe == "ludusavi.exe" then
        payload.unpack({})
    else
        os.tryrm(dir)
        fs.mkdir_p(dir)
        shell.exec({ "tar", "-xzf", archive, "-C", dir })
        shell.exec({ "chmod", "+x", dir .. "/" .. exe })
    end

    payload.require({ exe })
    return true
end

function config()
    xvm.add("ludusavi", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("ludusavi")
    return true
end
