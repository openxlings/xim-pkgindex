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
    hook_access = {"user"},   -- config() writes a shortcut of the person's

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
            ["latest"] = { ref = "0.9.6" },
            ["0.9.6"] = {
                x86_64 = {
                    url = "https://github.com/gale-labs/gale/releases/download/v0.9.6/gale-v0.9.6-linux-x86_64.tar.gz",
                    sha256 = "b10f7ec5821fe877dda1c069f540fbdd3e08046d8f051a55092dbd0b5bc38295",
                },
            },
            ["0.9.5"] = {
                x86_64 = {
                    url = "https://github.com/gale-labs/gale/releases/download/v0.9.5/gale-v0.9.5-linux-x86_64.tar.gz",
                    sha256 = "e758077f924d3d95f5afc46b9ea93049e99338a63b06b2071cf8a40fa3402af0",
                },
            },
            ["0.9.1"] = {
                x86_64 = {
                    url = "https://github.com/gale-labs/gale/releases/download/v0.9.1/gale-v0.9.1-linux-x86_64.tar.gz",
                    sha256 = "54746291d0619a8eb339c1cc66a83aa380d7a68e4be7cf926e5bc1a36b2b0f90",
                },
            },
            ["0.9.0"] = {
                x86_64 = {
                    url = "https://github.com/gale-labs/gale/releases/download/v0.9.0/gale-v0.9.0-linux-x86_64.tar.gz",
                    sha256 = "8db1befaaddc1f78e074535a18df701e29d9c233c38f1fef9924d7d437911f08",
                },
            },
        },
        macosx = {
            strip = 1,
            ["latest"] = { ref = "0.9.6" },
            ["0.9.6"] = {
                aarch64 = {
                    url = "https://github.com/gale-labs/gale/releases/download/v0.9.6/gale-v0.9.6-macos-arm64.tar.gz",
                    sha256 = "7309d940633763d65f881a3ba99b3863d6976de5e51c728c6ba623724260173d",
                },
            },
            ["0.9.5"] = {
                aarch64 = {
                    url = "https://github.com/gale-labs/gale/releases/download/v0.9.5/gale-v0.9.5-macos-arm64.tar.gz",
                    sha256 = "836ac499798a322f4ce7a882577fb40ad2d1d001b7d5d4ef3cd9cebe6c7101ee",
                },
            },
            ["0.9.1"] = {
                aarch64 = {
                    url = "https://github.com/gale-labs/gale/releases/download/v0.9.1/gale-v0.9.1-macos-arm64.tar.gz",
                    sha256 = "0653100108d3784a6d30255f97448d345b8e5d72c41c683dfe312f5d38364b23",
                },
            },
            ["0.9.0"] = {
                aarch64 = {
                    url = "https://github.com/gale-labs/gale/releases/download/v0.9.0/gale-v0.9.0-macos-arm64.tar.gz",
                    sha256 = "b017f55f174e64ac71d59bb1af377f74fe53705117b0eb2fa42ee4d09178b323",
                },
            },
        },
        windows = {
            strip = 1,
            ["latest"] = { ref = "0.9.6" },
            ["0.9.6"] = {
                x86_64 = {
                    url = "https://github.com/gale-labs/gale/releases/download/v0.9.6/gale-v0.9.6-windows-x86_64.zip",
                    sha256 = "52cc832e38868ada22c8a979bf6d994535f9f00c84ac7105d1381d602546c896",
                },
            },
            ["0.9.5"] = {
                x86_64 = {
                    url = "https://github.com/gale-labs/gale/releases/download/v0.9.5/gale-v0.9.5-windows-x86_64.zip",
                    sha256 = "3f69444751ee2042d3f451badfbaaae62127d7bf661b7aa7f5566f0a4ec9e4e8",
                },
            },
            ["0.9.1"] = {
                x86_64 = {
                    url = "https://github.com/gale-labs/gale/releases/download/v0.9.1/gale-v0.9.1-windows-x86_64.zip",
                    sha256 = "6be4992bf439e6356f5514478597ca2aa04666630adedd8c1e39125589c118a2",
                },
            },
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
import("xim.pkgindex.shortcut")

local function stored_version()
    -- xvm.add qualifies secondary-index keys; xvm.remove expects the stored key.
    local store = pkginfo.install_dir():gsub("\\", "/"):match("/([^/]+)/[^/]+/?$") or ""
    local namespace = store:match("^(.-)%-x%-")
    local version = pkginfo.version()
    if namespace and namespace ~= "" and namespace ~= "xim" then
        return namespace .. ":" .. version
    end
    return version
end

function install()
    local root = pkginfo.install_dir()
    if not fs.is_file(root .. "/gale") and not fs.is_file(root .. "/gale.exe") then
        error("gale CLI binary missing after install: " .. root .. "/gale")
    end
    if not fs.is_file(root .. "/gale-desktop") and not fs.is_file(root .. "/gale-desktop.exe") then
        error("gale-desktop binary missing after install: " .. root .. "/gale-desktop")
    end
    return true
end

function config()
    local bindir = pkginfo.install_dir()
    xvm.add("gale", { bindir = bindir })
    xvm.add("gale-desktop", {
        bindir = bindir,
        binding = "gale@" .. pkginfo.version(),
    })
    local desktop_exe = bindir .. "/gale-desktop.exe"
    if fs.is_file(desktop_exe) then
        shortcut.create{
            name = "Gale",
            target = desktop_exe,
            description = "Gale local multi-protocol AI gateway",
        }
    end
    return true
end

function uninstall()
    local version = stored_version()
    shortcut.remove{ name = "Gale" }
    xvm.remove("gale-desktop", version)
    xvm.remove("gale", version)
    return true
end
