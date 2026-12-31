-- Miyu terminal edition (core + miyu-tui + bundled resources).
-- Upstream official release archives (miyu-agent/miyu) each contain a single
-- top-level directory `miyu-<version>-<os>-<arch>/`:
--   * linux-x86_64 / linux-aarch64 / macos-aarch64:
--       miyu, miyu-extract, miyu-sandbox, miyu-watchdog, miyu-tui,
--       resources/, LICENSE, README.txt, THIRD-PARTY-LICENSES.txt
--   * windows-x86_64:
--       miyu.exe, miyu-extract.exe, miyu-sandbox.exe, miyu-tui.exe,
--       resources/, LICENSE, README.txt, THIRD-PARTY-LICENSES.txt
--
-- Differences from upstream packaging/install.sh (by design for xlings isolation):
--   * No sudo, no host package manager (apt/dnf/zypper/pacman), no shell profile
--     or PATH edits, no ~/.local/bin symlinks, and no ~/.local/share/mime XML.
--   * No install.toml marker is written, so `miyu upgrade` will not treat the
--     xlings store directory as a `channel = "script"` install and overwrite it.
--
-- Linux ELF DT_NEEDED measured on v2026.12.10 linux-x86_64:
--   * miyu / miyu-tui: libgcc_s.so.1, libm.so.6, libc.so.6 (GLIBC_2.39, GCC_4.2.0)
--   * miyu-extract / miyu-sandbox / miyu-watchdog: libgcc_s.so.1, libc.so.6 (GLIBC_2.34, GCC_4.2.0)
-- Windows MSVC builds statically link the CRT (-C target-feature=+crt-static),
-- so no xim:vcruntime dependency is required.
-- Upstream GLOBAL release only; no CN mirror is verified yet.

package = {
    spec = "2",
    name = "miyu",
    namespace = "miyu-agent",
    description = "User-friendly, extensible AI agent harness (terminal edition: core and miyu-tui)",
    homepage = "https://miyu-agent.github.io/",
    authors = {"miyu-agent"},
    maintainers = {"https://github.com/miyu-agent/miyu/graphs/contributors"},
    licenses = {"AGPL-3.0-or-later"},
    repo = "https://github.com/miyu-agent/miyu",
    docs = "https://miyu-agent.github.io/",

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"ai", "agent", "tools"},
    keywords = {"miyu", "agent", "harness", "tui", "cli", "rust"},
    programs = {"miyu"},
    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/miyu-agent/miyu/releases",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            x86_64 = "https://github.com/miyu-agent/miyu/releases/download/${tag}/miyu-${version}-linux-x86_64.tar.gz",
                            aarch64 = "https://github.com/miyu-agent/miyu/releases/download/${tag}/miyu-${version}-linux-aarch64.tar.gz",
                        },
                        macosx = {
                            aarch64 = "https://github.com/miyu-agent/miyu/releases/download/${tag}/miyu-${version}-macos-aarch64.tar.gz",
                        },
                        windows = {
                            x86_64 = "https://github.com/miyu-agent/miyu/releases/download/${tag}/miyu-${version}-windows-x86_64.zip",
                        },
                    },
                },
            },
        },
    },

    xpm = {
        source = "https://github.com/miyu-agent/miyu/releases/download/v${version}/miyu-${version}-${os}-${arch}.${ext}",
        linux = {
            deps = {
                runtime = { "xim:glibc@>=2.39", "xim:gcc-runtime@>=15.1.0" },
            },
            ["latest"] = { ref = "2026.12.10" },
            ["2026.12.10"] = {
                sha256 = {
                    x86_64 = "3ab698bbacefa221e2aecef5eb72038a6524b90c76ead5408a96fba9a5894c06",
                    aarch64 = "f8a7424c687c912a3249815c9c930d83bccaee805b7fbeb55d357d4053097a97",
                },
            },
        },
        macosx = {
            ["latest"] = { ref = "2026.12.10" },
            ["2026.12.10"] = {
                aarch64 = {
                    url = "https://github.com/miyu-agent/miyu/releases/download/v2026.12.10/miyu-2026.12.10-macos-aarch64.tar.gz",
                    sha256 = "7b8794d620d49e011a83db960acd6a6731d24dc8b1e06b9bfcd2bfebb1a20914",
                },
            },
        },
        windows = {
            ["latest"] = { ref = "2026.12.10" },
            ["2026.12.10"] = {
                x86_64 = {
                    url = "https://github.com/miyu-agent/miyu/releases/download/v2026.12.10/miyu-2026.12.10-windows-x86_64.zip",
                    sha256 = "22d3e69c6a902020da4e772a250d99741439b4c64624e989998843a8bc2d8b8a",
                },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local UNIX_BINS = { "miyu", "miyu-extract", "miyu-sandbox", "miyu-watchdog", "miyu-tui" }
local UNIX_FILES = { "miyu", "miyu-extract", "miyu-sandbox", "miyu-watchdog", "miyu-tui", "LICENSE" }
local WIN_FILES = { "miyu.exe", "miyu-extract.exe", "miyu-sandbox.exe", "miyu-tui.exe", "LICENSE" }

function install()
    local archive = tostring(pkginfo.install_file())
    local normalized = archive:gsub("\\", "/")
    local is_win = normalized:match("%.zip$") ~= nil
    local dir = pkginfo.install_dir()
    local basename = normalized:match("([^/]+)$") or normalized
    local stem = basename:gsub("%.tar%.gz$", ""):gsub("%.zip$", "")

    if is_win then
        payload.unpack{ extracted = { stem }, strip = 1 }
    else
        os.tryrm(dir)
        local parent = normalized:match("^(.*)/[^/]+$") or "."
        local extracted = parent .. "/" .. stem
        if os.isfile(archive) then
            fs.mkdir(dir)
            fs.extract(normalized, dir, { strip = 1 })
        elseif os.isdir(extracted) then
            os.mv(extracted, dir)
        else
            error("miyu: neither archive (" .. archive .. ") nor extracted directory (" .. extracted .. ") exists")
        end
        for _, bin in ipairs(UNIX_BINS) do
            local p = dir .. "/" .. bin
            if os.isfile(p) then
                fs.chmod(p, "+x")
            end
        end
    end

    payload.require(is_win and WIN_FILES or UNIX_FILES)
    if not os.isdir(dir .. "/resources") then
        error("miyu: resources directory is missing from " .. dir)
    end
    return true
end

function config()
    xvm.add("miyu", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("miyu")
    return true
end
