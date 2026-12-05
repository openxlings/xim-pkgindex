-- Official sharkdp/vivid v0.11.1 archives, downloaded and SHA256-verified.
-- Linux x86_64 uses the static musl build. The aarch64 GNU build needs
-- libgcc_s.so.1, libpthread.so.0 and libc.so.6 (GLIBC_2.17), supplied below.
-- Windows uses the GNU build: imports are Windows/UCRT DLLs only, not MinGW
-- runtime DLLs or VCRUNTIME140.dll. No Windows aarch64 asset is published.
-- Installation does not set LS_COLORS or edit shell configuration.
package = {
    spec = "2",
    name = "vivid",
    description = "A themeable generator for the LS_COLORS environment variable",
    homepage = "https://github.com/sharkdp/vivid",
    repo = "https://github.com/sharkdp/vivid",
    docs = "https://github.com/sharkdp/vivid#readme",
    authors = { "sharkdp" },
    licenses = { "MIT", "Apache-2.0" },
    type = "package",
    archs = { "x86_64", "aarch64" },
    status = "stable",
    categories = { "cli", "tools" },
    keywords = { "colors", "ls", "themes", "LS_COLORS" },
    programs = { "vivid" },
    xvm_enable = true,
    extensions = {
        autoupdate = {
            source = "https://github.com/sharkdp/vivid/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/sharkdp/vivid/releases/download/${tag}/vivid-${tag}-x86_64-unknown-linux-musl.tar.gz",
                            aarch64 = "https://github.com/sharkdp/vivid/releases/download/${tag}/vivid-${tag}-aarch64-unknown-linux-gnu.tar.gz",
                        },
                        macosx = {
                            x86_64 = "https://github.com/sharkdp/vivid/releases/download/${tag}/vivid-${tag}-x86_64-apple-darwin.tar.gz",
                            aarch64 = "https://github.com/sharkdp/vivid/releases/download/${tag}/vivid-${tag}-aarch64-apple-darwin.tar.gz",
                        },
                        windows = {
                            x86_64 = "https://github.com/sharkdp/vivid/releases/download/${tag}/vivid-${tag}-x86_64-pc-windows-gnu.zip",
                        },
                    },
                },
            },
        },
    },
    xpm = {
        linux = {
            -- Runtime declarations cover the dynamically linked aarch64 build.
            deps = { runtime = { "xim:glibc@>=2.39", "xim:gcc-runtime@15.1.0" } },
            source = "https://github.com/sharkdp/vivid/releases/download/v${version}/vivid-v${version}-${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.11.1" },
            ["0.11.1"] = {
                arch_alias = {
                    x86_64 = "x86_64-unknown-linux-musl",
                    aarch64 = "aarch64-unknown-linux-gnu",
                },
                sha256 = {
                    x86_64 = "f1a80a39c75ceae43c4187f302e66c0a45d941ed1479456a0d5ddef665663181",
                    aarch64 = "99bf6438b3403bc9255a83363fe5ed49a0f8bd86377a561420836af14dc8e9ee",
                },
            },
        },
        macosx = {
            source = "https://github.com/sharkdp/vivid/releases/download/v${version}/vivid-v${version}-${arch}-apple-darwin.tar.gz",
            ["latest"] = { ref = "0.11.1" },
            ["0.11.1"] = {
                sha256 = {
                    x86_64 = "b10548ea09e54d3015fb348466d0c33356106e52e8848545dc5b40fbe57b5547",
                    aarch64 = "82b23caf7c2fd0adeead0df197c76d5d997c57887a6265e7e63e729daec18570",
                },
            },
        },
        windows = {
            source = "https://github.com/sharkdp/vivid/releases/download/v${version}/vivid-v${version}-${arch}-pc-windows-gnu.zip",
            ["latest"] = { ref = "0.11.1" },
            ["0.11.1"] = {
                sha256 = {
                    x86_64 = "759ccc28a7361c63e59ac28a8df91b45f97866809af46a2d743abd85515c11b8",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local function required_files()
    local windows = tostring(pkginfo.install_file()):match("%.zip$") ~= nil
    return { windows and "vivid.exe" or "vivid", "LICENSE-MIT", "LICENSE-APACHE" }
end

function installed()
    return payload.present(required_files())
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local stem = assert(archive:match("([^/]+)$"), "vivid: missing archive filename")
    stem = stem:gsub("%.tar%.gz$", ""):gsub("%.zip$", "")
    payload.unpack{ extracted = stem, strip = 1 }
    payload.require(required_files())
    return true
end

function config()
    xvm.add("vivid", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("vivid")
    return true
end
