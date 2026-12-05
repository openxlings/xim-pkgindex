-- The official web/server flavor embeds the complete browser UI in gopeed.
-- Both Linux ELFs are static (no PT_INTERP or DT_NEEDED). Windows imports
-- kernel32.dll only, with no delay imports; macOS uses system libraries.
-- No Flutter desktop runtime, daemon, or browser installation is needed.
package = {
    spec = "2",
    name = "gopeed",
    description = "Gopeed download manager with embedded web UI and headless HTTP API server",
    homepage = "https://gopeed.com",
    repo = "https://github.com/GopeedLab/gopeed",
    docs = "https://docs.gopeed.com",
    maintainers = {"GopeedLab"},
    licenses = {"GPL-3.0"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "network"},
    keywords = {"gopeed", "download", "http", "bittorrent", "web", "server"},
    programs = {"gopeed"},
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/GopeedLab/gopeed/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/GopeedLab/gopeed/releases/download/${tag}/gopeed-web-v${version}-linux-amd64.zip",
                        aarch64 = "https://github.com/GopeedLab/gopeed/releases/download/${tag}/gopeed-web-v${version}-linux-arm64.zip",
                    },
                    macosx = {
                        x86_64 = "https://github.com/GopeedLab/gopeed/releases/download/${tag}/gopeed-web-v${version}-macos-amd64.zip",
                        aarch64 = "https://github.com/GopeedLab/gopeed/releases/download/${tag}/gopeed-web-v${version}-macos-arm64.zip",
                    },
                    windows = {
                        x86_64 = "https://github.com/GopeedLab/gopeed/releases/download/${tag}/gopeed-web-v${version}-windows-amd64.zip",
                        aarch64 = "https://github.com/GopeedLab/gopeed/releases/download/${tag}/gopeed-web-v${version}-windows-arm64.zip",
                    },
                } },
            },
        },
    },
    xpm = {
        source = "https://github.com/GopeedLab/gopeed/releases/download/v${version}/gopeed-web-v${version}-${os}-${arch_alias}.zip",
        linux = {
            ["latest"] = { ref = "2.0.0" },
            ["2.0.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "53fab803dc7d927016370e440be34284da17e5a5c99f92575bea1019b7e3371d",
                    aarch64 = "16689df0be23a5f819571eaee2942e3e173e74828a5efbd4ef48ad369470c7cc",
                },
            },
        },
        macosx = {
            source = "https://github.com/GopeedLab/gopeed/releases/download/v${version}/gopeed-web-v${version}-macos-${arch_alias}.zip",
            ["latest"] = { ref = "2.0.0" },
            ["2.0.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "3b75dd384d425bc4e9c20669b4ec9c52e4cb1f1665162d46abd1715444608ece",
                    aarch64 = "9cd6c74a62ab3c250b1f89807cc612ecfe8f1ad655084107e8db38af8aa66b6b",
                },
            },
        },
        windows = {
            ["latest"] = { ref = "2.0.0" },
            ["2.0.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "6c0399d34416b67044dbdd03c486efb19b6b93255202c427663f6a08438a3cc5",
                    aarch64 = "51dc0b7cca9ed1b5c72cf04b3e5bf59f01002a90a025a0879bdb25a1d14e3dd4",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")
import("xim.pkgindex.shell")

function installed()
    return payload.present({ "gopeed" }) or payload.present({ "gopeed.exe" })
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local stem = assert(archive:match("([^/]+)%.zip$"), "gopeed: expected the official web ZIP")
    local is_win = stem:match("%-windows%-") ~= nil
    local exe = is_win and "gopeed.exe" or "gopeed"
    payload.unpack{ extracted = stem, strip = 1 }
    payload.require({ exe })
    if not is_win then shell.exec({ "chmod", "+x", pkginfo.install_dir() .. "/" .. exe }) end
    return true
end

function config()
    xvm.add("gopeed", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("gopeed")
    return true
end
