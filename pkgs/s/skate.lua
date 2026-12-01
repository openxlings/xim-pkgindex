-- Official v1.1.0 archives: SHA256 verified against checksums.txt, GitHub asset
-- digests, and downloaded bytes. Each archive contains its own filename stem
-- directory with skate[.exe], LICENSE, and README.md. No Windows arm64 asset.
-- Skate v1+ is local-only: no Charm Cloud account or synchronization. Upstream
-- uses Badger's default storage options, not an encrypted-at-rest store.
package = {
    spec = "2",
    name = "skate",
    description = "A local personal key-value store for text and binary data",
    homepage = "https://github.com/charmbracelet/skate",
    repo = "https://github.com/charmbracelet/skate",
    docs = "https://github.com/charmbracelet/skate#readme",
    authors = {"Charmbracelet"},
    licenses = {"MIT"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "database"},
    keywords = {"skate", "key-value", "local", "cli", "charm"},
    programs = {"skate"},
    xvm_enable = true,
    extensions = {
        autoupdate = {
            source = "https://github.com/charmbracelet/skate/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/charmbracelet/skate/releases/download/${tag}/skate_${version}_Linux_x86_64.tar.gz",
                        aarch64 = "https://github.com/charmbracelet/skate/releases/download/${tag}/skate_${version}_Linux_arm64.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/charmbracelet/skate/releases/download/${tag}/skate_${version}_Darwin_x86_64.tar.gz",
                        aarch64 = "https://github.com/charmbracelet/skate/releases/download/${tag}/skate_${version}_Darwin_arm64.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/charmbracelet/skate/releases/download/${tag}/skate_${version}_Windows_x86_64.zip",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/charmbracelet/skate/releases/download/v${version}/skate_${version}_Linux_${arch_alias}.tar.gz",
            ["latest"] = { ref = "1.1.0" },
            ["1.1.0"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "7bfb03f62dcb1c76a7dec55403b897a5b176da78bb9dfc783e678f03d0aae8ca",
                    aarch64 = "bb8b413929f4b17d87ec84920316151dbd14090331a7a8fa90958daa4c65a12c",
                },
            },
        },
        macosx = {
            source = "https://github.com/charmbracelet/skate/releases/download/v${version}/skate_${version}_Darwin_${arch_alias}.tar.gz",
            ["latest"] = { ref = "1.1.0" },
            ["1.1.0"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "7ba15cdb3a1701a630c4dad31b0345d9b950955d5ad26df57ed7418bca6823bc",
                    aarch64 = "4d5502c93c2dcd281477d80f734d08ec5fee1074e413b68cb58fc3e233d690e8",
                },
            },
        },
        windows = {
            source = "https://github.com/charmbracelet/skate/releases/download/v${version}/skate_${version}_Windows_${arch_alias}.zip",
            ["latest"] = { ref = "1.1.0" },
            ["1.1.0"] = {
                arch_alias = { x86_64 = "x86_64" },
                sha256 = {
                    x86_64 = "c7378f0192c0cb0aaa07cd1057453e644d0be2101139d66ae20d28b48b6b8b52",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local function required_files()
    local windows = os.getenv("OS") == "Windows_NT"
        or tostring(pkginfo.install_file() or ""):match("%.zip$") ~= nil
    return { windows and "skate.exe" or "skate", "LICENSE", "README.md" }
end

function installed()
    return payload.present(required_files())
end

function install()
    local archive = tostring(pkginfo.install_file() or ""):gsub("\\", "/")
    local stem = (archive:match("([^/]+)$") or ""):gsub("%.tar%.gz$", ""):gsub("%.zip$", "")
    payload.unpack{ extracted = stem, strip = 1 }
    return payload.require(required_files())
end

function config()
    xvm.add("skate", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("skate")
    return true
end
