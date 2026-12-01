-- lnav - terminal log file navigator (tstack/lnav).
-- Release assets were downloaded and checked against GitHub's published SHA256
-- digests. The Windows ARM64-labelled archive contains x86-64 PE binaries, so
-- only the verified native x86_64 Windows build is declared.
package = {
    spec = "2",

    name = "lnav",
    description = "An advanced log file viewer for the terminal",
    homepage = "https://lnav.org/",
    authors = {"Timothy Stack"},
    maintainers = {"Timothy Stack"},
    licenses = {"BSD-2-Clause"},
    repo = "https://github.com/tstack/lnav",
    docs = "https://docs.lnav.org/",

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "logging", "terminal"},
    keywords = {"lnav", "log", "viewer", "terminal"},

    programs = {"lnav"},
    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/tstack/lnav/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/tstack/lnav/releases/download/v${version}/lnav-${version}-linux-musl-x86_64.zip",
                        aarch64 = "https://github.com/tstack/lnav/releases/download/v${version}/lnav-${version}-linux-musl-arm64.zip",
                    },
                    macosx = {
                        aarch64 = "https://github.com/tstack/lnav/releases/download/v${version}/lnav-${version}-aarch64-macos.zip",
                    },
                    windows = {
                        x86_64 = "https://github.com/tstack/lnav/releases/download/v${version}/lnav-${version}-windows-x86_64.zip",
                    },
                } },
            },
        },
    },

    xpm = {
        source = {
            -- CN = the same bytes at gitcode.com/xlings-res/lnav
            GLOBAL = "https://github.com/tstack/lnav/releases/download/v${version}/lnav-${version}-${arch_alias}.zip",
            CN = "https://gitcode.com/xlings-res/lnav/releases/download/${version}/lnav-${version}-${arch_alias}.zip",
        },
        linux = {
            ["latest"] = { ref = "0.14.1" },
            ["0.14.1"] = {
                arch_alias = { x86_64 = "linux-musl-x86_64", aarch64 = "linux-musl-arm64" },
                sha256 = {
                    x86_64 = "ec1750f0a6962eed6bb85ad4249457894f190e961277c56d69c47eecce9e705e",
                    aarch64 = "e605ac855af193b5c7201e2fd94372febec931c5721b50fdf828b3e5af90c677",
                },
                revision = 1,
            },
        },
        macosx = {
            ["latest"] = { ref = "0.14.1" },
            ["0.14.1"] = {
                arch_alias = { aarch64 = "aarch64-macos" },
                sha256 = {
                    aarch64 = "3b860ec5b2368e045a500c107006eee7077f9b66692dc17fcbf0b36a859f6631",
                },
                revision = 1,
            },
        },
        windows = {
            ["latest"] = { ref = "0.14.1" },
            ["0.14.1"] = {
                arch_alias = { x86_64 = "windows-x86_64" },
                sha256 = {
                    x86_64 = "6eacbc1c540837cfef3bc555e985027d91638023462ecc96616c14ef49f521a1",
                },
                revision = 1,
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local POSIX_FILES = {"lnav", "lnav.1", "NEWS.md", "README"}
local WINDOWS_FILES = {"bin/lnav.exe", "bin/msys-2.0.dll", "share/man/man1/lnav.1"}

function installed()
    return payload.present(POSIX_FILES) or payload.present(WINDOWS_FILES)
end

function install()
    payload.unpack({ extracted = "lnav-" .. pkginfo.version(), strip = 1 })
    if tostring(pkginfo.install_file()):find("-windows-", 1, true) then
        payload.require(WINDOWS_FILES)
    else
        payload.require(POSIX_FILES)
    end
    return true
end

function config()
    if payload.present(WINDOWS_FILES) then
        xvm.add("lnav", { bindir = pkginfo.install_dir() .. "/bin" })
    else
        xvm.add("lnav", { bindir = pkginfo.install_dir() })
    end
    return true
end

function uninstall()
    xvm.remove("lnav")
    return true
end
