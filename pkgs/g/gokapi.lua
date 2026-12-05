-- Upstream v2.2.4 archives contain only gokapi (gokapi.exe on Windows).
-- License and corresponding source: https://github.com/Forceu/Gokapi/tree/v2.2.4
-- Installation never starts the server or writes its runtime configuration.
package = {
    spec = "2",
    name = "gokapi",
    description = "Self-hosted file sharing server with expiring download links",
    homepage = "https://github.com/Forceu/Gokapi",
    authors = {"Forceu"},
    maintainers = {"Forceu"},
    licenses = {"AGPL-3.0"},
    repo = "https://github.com/Forceu/Gokapi",
    docs = "https://gokapi.readthedocs.io/",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"network", "tools"},
    keywords = {"gokapi", "file-sharing", "server", "download"},
    programs = {"gokapi"},
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/Forceu/Gokapi/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/Forceu/Gokapi/releases/download/${tag}/gokapi-${version}_linux-amd64.zip",
                        aarch64 = "https://github.com/Forceu/Gokapi/releases/download/${tag}/gokapi-${version}_linux-arm64.zip",
                    },
                    macosx = {
                        x86_64 = "https://github.com/Forceu/Gokapi/releases/download/${tag}/gokapi-${version}_darwin-amd64.zip",
                        aarch64 = "https://github.com/Forceu/Gokapi/releases/download/${tag}/gokapi-${version}_darwin-arm64.zip",
                    },
                    windows = {
                        x86_64 = "https://github.com/Forceu/Gokapi/releases/download/${tag}/gokapi-${version}_windows-amd64.zip",
                        aarch64 = "https://github.com/Forceu/Gokapi/releases/download/${tag}/gokapi-${version}_windows-arm64.zip",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/Forceu/Gokapi/releases/download/v${version}/gokapi-${version}_linux-${arch_alias}.zip",
            ["latest"] = { ref = "2.2.4" },
            ["2.2.4"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "51dbf724c94f8afa0b40fb1ef63a1fe418e7996e7b9536e1f0a5da695b8e18ef",
                    aarch64 = "9f82cfb96fc48ac9bdfb94584dc6ba4648de1ac4fcd1276d2dd5a7e0f80398f7",
                },
            },
        },
        macosx = {
            source = "https://github.com/Forceu/Gokapi/releases/download/v${version}/gokapi-${version}_darwin-${arch_alias}.zip",
            ["latest"] = { ref = "2.2.4" },
            ["2.2.4"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "bcdf00dbe2f18b37341c659a8be3622529c8f88b43781e233d1fa4366647d76b",
                    aarch64 = "d6d6fe3f94338b1323e3eb67fa47a78bdf52018fa0aaba6ed0403f1d5e9d18c4",
                },
            },
        },
        windows = {
            source = "https://github.com/Forceu/Gokapi/releases/download/v${version}/gokapi-${version}_windows-${arch_alias}.zip",
            ["latest"] = { ref = "2.2.4" },
            ["2.2.4"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "dfb72a5fc05086f8a32ded56e6a22a54cefeb46553c9c69cc365e028300164ef",
                    aarch64 = "a8227607a451af9ee2cf5c01d4c551368719a22bf5b344d71d361d942a291aa5",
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
    return tostring(pkginfo.install_file()):find("_windows-", 1, true) and "gokapi.exe" or "gokapi"
end

function installed()
    return payload.present({executable()})
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local parent = assert(archive:match("^(.*)/[^/]+%.zip$"), "gokapi: expected a zip archive")
    if executable() == "gokapi.exe" then
        payload.unpack{}
    else
        -- The framework expands flat POSIX zips beside the downloaded archive.
        local dir = pkginfo.install_dir()
        os.tryrm(dir)
        fs.mkdir_p(dir)
        os.mv(parent .. "/gokapi", dir .. "/gokapi")
        shell.exec({"chmod", "+x", dir .. "/gokapi"})
    end
    return payload.require({executable()})
end

function config()
    xvm.add("gokapi", {bindir = pkginfo.install_dir()})
    return true
end

function uninstall()
    xvm.remove("gokapi")
    return true
end
