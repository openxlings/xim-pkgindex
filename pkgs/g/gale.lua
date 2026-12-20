package = {
    spec = "3",

    name = "gale",
    description = "Local multi-protocol AI gateway (OpenAI, Claude, Gemini, Responses) with stream-safe failover",

    maintainers = {"gale-labs"},
    licenses = {"Apache-2.0"},
    repo = "https://github.com/gale-labs/gale",
    docs = "https://github.com/gale-labs/gale#readme",

    -- xim pkg info
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "dev",
    categories = {"ai", "proxy", "gateway"},
    keywords = {"ai", "llm", "proxy", "gateway", "openai", "anthropic", "gemini", "responses", "relay"},

    programs = {"gale"},
    xvm_enable = true,

    -- Upstream releases cover linux x86_64, macOS arm64 (aarch64), and windows x86_64.
    -- Each archive extracts with one top-level directory (`gale-v<ver>-<platform>/`).
    -- No CN mirror is verified, so autoupdate declares GLOBAL only.
    extensions = {
        autoupdate = {
            source = "https://github.com/gale-labs/gale/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/gale-labs/gale/releases/download/v${version}/gale-v${version}-linux-x86_64.tar.gz",
                        },
                        macosx = {
                            aarch64 = "https://github.com/gale-labs/gale/releases/download/v${version}/gale-v${version}-macos-arm64.tar.gz",
                        },
                        windows = {
                            x86_64 = "https://github.com/gale-labs/gale/releases/download/v${version}/gale-v${version}-windows-x86_64.zip",
                        },
                    },
                },
            },
        },
    },

    xpm = {
        linux = {
            strip = 1,
            -- Root `gale` CLI is a dynamic glibc ELF (RUNPATH=$ORIGIN;
            -- measured DT_NEEDED: libm.so.6, libc.so.6, ld-linux-x86-64.so.2;
            -- max symbol version GLIBC_2.38). The sibling `gale-desktop` app
            -- bundles its own private loader and library closure under
            -- `lib/desktop/` and is launched via `gale-desktop`.
            deps = {
                runtime = {
                    "xim:glibc@>=2.39",
                },
            },
            ["latest"] = { ref = "0.9.0" },
            ["0.9.0"] = {
                x86_64 = {
                    url = "https://github.com/gale-labs/gale/releases/download/v0.9.0/gale-v0.9.0-linux-x86_64.tar.gz",
                    sha256 = "8db1befaaddc1f78e074535a18df701e29d9c233c38f1fef9924d7d437911f08",
                },
            },
        },
        macosx = {
            strip = 1,
            ["latest"] = { ref = "0.9.0" },
            ["0.9.0"] = {
                aarch64 = {
                    url = "https://github.com/gale-labs/gale/releases/download/v0.9.0/gale-v0.9.0-macos-arm64.tar.gz",
                    sha256 = "b017f55f174e64ac71d59bb1af377f74fe53705117b0eb2fa42ee4d09178b323",
                },
            },
        },
        windows = {
            strip = 1,
            ["latest"] = { ref = "0.9.0" },
            ["0.9.0"] = {
                x86_64 = {
                    url = "https://github.com/gale-labs/gale/releases/download/v0.9.0/gale-v0.9.0-windows-x86_64.zip",
                    sha256 = "4557e64cf6810d2df03882b3d8acf63f5a8c018aa5c254a35de47604568d6d2f",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.libxpkg.fs")

function install()
    local root = pkginfo.install_dir()
    if not fs.is_file(root .. "/gale") and not fs.is_file(root .. "/gale.exe") then
        error("gale CLI binary missing after install: " .. root .. "/gale")
    end
    return true
end

function config()
    xvm.add("gale", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("gale")
    return true
end
