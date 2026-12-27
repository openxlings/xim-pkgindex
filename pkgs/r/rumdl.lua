-- Official flat prebuilt archives. The Linux musl binaries have no dynamic
-- interpreter or DT_NEEDED libraries. Windows is deferred until its MSVC
-- runtime dependency and installation lifecycle are verified.
package = {
    spec = "3",
    name = "rumdl",
    namespace = "rvben",
    description = "Rust-based Markdown linter and formatter",
    homepage = "https://rumdl.dev/",
    repo = "https://github.com/rvben/rumdl",
    docs = "https://github.com/rvben/rumdl#readme",
    licenses = {"MIT"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"cli", "linter", "tools"},
    keywords = {"markdown", "linter", "formatter", "rust"},
    programs = {"rumdl"},
    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/rvben/rumdl/releases",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            x86_64 = "https://github.com/rvben/rumdl/releases/download/${tag}/rumdl-${tag}-x86_64-unknown-linux-musl.tar.gz",
                            aarch64 = "https://github.com/rvben/rumdl/releases/download/${tag}/rumdl-${tag}-aarch64-unknown-linux-musl.tar.gz",
                        },
                        macosx = {
                            x86_64 = "https://github.com/rvben/rumdl/releases/download/${tag}/rumdl-${tag}-x86_64-apple-darwin.tar.gz",
                            aarch64 = "https://github.com/rvben/rumdl/releases/download/${tag}/rumdl-${tag}-aarch64-apple-darwin.tar.gz",
                        },
                    },
                    required = true,
                },
            },
        },
    },

    xpm = {
        linux = {
            strip = 0,
            ["latest"] = { ref = "0.4.2" },
            ["0.4.2"] = {
                x86_64 = {
                    url = "https://github.com/rvben/rumdl/releases/download/v0.4.2/rumdl-v0.4.2-x86_64-unknown-linux-musl.tar.gz",
                    sha256 = "0e095a6c1f26f59fb9afbd5e330ace2fb6a389f8b04faa808d562d02bd95ea35",
                },
                aarch64 = {
                    url = "https://github.com/rvben/rumdl/releases/download/v0.4.2/rumdl-v0.4.2-aarch64-unknown-linux-musl.tar.gz",
                    sha256 = "a38b39d67e650c1e8133df66a0eed2406a7ed441aec0cd12e4e1381ef8b4c810",
                },
            },
        },
        macosx = {
            strip = 0,
            ["latest"] = { ref = "0.4.2" },
            ["0.4.2"] = {
                x86_64 = {
                    url = "https://github.com/rvben/rumdl/releases/download/v0.4.2/rumdl-v0.4.2-x86_64-apple-darwin.tar.gz",
                    sha256 = "d3791b32dfd07b471e38d2a560a520009e641e074adc84960ae999efba75093d",
                },
                aarch64 = {
                    url = "https://github.com/rvben/rumdl/releases/download/v0.4.2/rumdl-v0.4.2-aarch64-apple-darwin.tar.gz",
                    sha256 = "955132f6a20e44fcfb1bac4b1ae53996e463b00679ee27fb752f4f70c70531b6",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.libxpkg.fs")
import("xim.libxpkg.path")

function installed()
    local dir = pkginfo.install_dir()
    return fs.is_file(path.join(dir, "rumdl")) and fs.is_file(path.join(dir, "LICENSE"))
end

function install()
    -- Spec 3 has already landed the flat archive in install_dir.
    if not installed() then error("rumdl executable or license is missing") end
    return true
end

function config()
    xvm.add("rumdl", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("rumdl")
    return true
end
