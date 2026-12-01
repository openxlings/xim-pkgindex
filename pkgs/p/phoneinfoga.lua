-- Checksums are from the signed upstream phoneinfoga_checksums.txt manifest.
-- Official tarballs contain only phoneinfoga (phoneinfoga.exe on Windows).
package = {
    spec = "2",
    name = "phoneinfoga",
    description = "Phone number information analysis tool for authorized investigations",
    homepage = "https://sundowndev.github.io/phoneinfoga/",
    repo = "https://github.com/sundowndev/phoneinfoga",
    docs = "https://sundowndev.github.io/phoneinfoga/",
    authors = { "sundowndev" },
    licenses = { "GPL-3.0" },
    type = "package",
    archs = { "x86_64", "aarch64" },
    status = "stable",
    categories = { "tools", "security" },
    keywords = { "phone", "osint", "security" },
    programs = { "phoneinfoga" },
    xvm_enable = true,
    extensions = {
        autoupdate = {
            source = "https://github.com/sundowndev/phoneinfoga/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/sundowndev/phoneinfoga/releases/download/${tag}/phoneinfoga_Linux_x86_64.tar.gz",
                        aarch64 = "https://github.com/sundowndev/phoneinfoga/releases/download/${tag}/phoneinfoga_Linux_arm64.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/sundowndev/phoneinfoga/releases/download/${tag}/phoneinfoga_Darwin_x86_64.tar.gz",
                        aarch64 = "https://github.com/sundowndev/phoneinfoga/releases/download/${tag}/phoneinfoga_Darwin_arm64.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/sundowndev/phoneinfoga/releases/download/${tag}/phoneinfoga_Windows_x86_64.tar.gz",
                        aarch64 = "https://github.com/sundowndev/phoneinfoga/releases/download/${tag}/phoneinfoga_Windows_arm64.tar.gz",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/sundowndev/phoneinfoga/releases/download/v${version}/phoneinfoga_Linux_${arch_alias}.tar.gz",
            ["latest"] = { ref = "2.11.0" },
            ["2.11.0"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "6173dfc4ec009a6fe688068bac5a250646f5a8f56409098f5edcc7e404b12a52",
                    aarch64 = "bc8ed51e3e20fe4b82999aac16a7925f783562346563ba4b26e33c90434cd58b",
                },
            },
        },
        macosx = {
            source = "https://github.com/sundowndev/phoneinfoga/releases/download/v${version}/phoneinfoga_Darwin_${arch_alias}.tar.gz",
            ["latest"] = { ref = "2.11.0" },
            ["2.11.0"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "3990bacad224b1867d4e76cb06b83d01c9a0e87b529cc8e4e32bcb3e39793d28",
                    aarch64 = "5d259853e698fc1b8e1fd620b5416b9815df5b709a0edae53ca89b59ab6578a2",
                },
            },
        },
        windows = {
            source = "https://github.com/sundowndev/phoneinfoga/releases/download/v${version}/phoneinfoga_Windows_${arch_alias}.tar.gz",
            ["latest"] = { ref = "2.11.0" },
            ["2.11.0"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "86cb62fb67221201feb414a21b2b2c3e18017884c581a826e8c4bf92ba3b8531",
                    aarch64 = "896b40c30db4511e0bc7c10aed98332c5dfa57ecd1660b844c48275c30962b02",
                },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local function required_files()
    return { os.getenv("OS") == "Windows_NT" and "phoneinfoga.exe" or "phoneinfoga" }
end

function installed()
    return payload.present(required_files())
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local parent = assert(archive:match("^(.*)/[^/]+$"), "phoneinfoga: archive parent is missing")
    local dir = pkginfo.install_dir()
    -- The runtime extracts these flat tarballs beside the archive.
    os.tryrm(dir)
    fs.mkdir_p(dir)
    for _, file in ipairs(required_files()) do
        local src = parent .. "/" .. file
        if not os.isfile(src) then error("phoneinfoga: missing extracted file " .. src) end
        os.mv(src, dir .. "/" .. file)
    end
    return payload.require(required_files())
end

function config()
    xvm.add("phoneinfoga", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("phoneinfoga")
    return true
end
