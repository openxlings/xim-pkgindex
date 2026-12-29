-- ccache - Fast C/C++ compiler cache.
--
-- Verified against ccache/ccache release v4.14.4 (SHA-256 computed from the
-- downloaded official release archives):
--   linux/x86_64    ccache-4.14.4-linux-x86_64-musl-static.tar.gz   (static-pie ELF, no DT_NEEDED)
--   linux/aarch64   ccache-4.14.4-linux-aarch64-musl-static.tar.gz
--   macosx/x86_64   ccache-4.14.4-darwin.tar.gz                     (universal Mach-O: x86_64 + arm64)
--   macosx/aarch64  ccache-4.14.4-darwin.tar.gz                     (universal Mach-O: x86_64 + arm64)
--   windows/x86_64  ccache-4.14.4-windows-x86_64.zip
--   windows/aarch64 ccache-4.14.4-windows-aarch64.zip
--
-- Upstream also publishes glibc, riscv64, s390x, and .tar.xz variants, which
-- are outside `archs`. Every archive wraps its payload in a single top-level
-- directory (`ccache-<ver>-<platform>/`) containing `ccache`/`ccache.exe` and
-- `LICENSE.md`.

package = {
    spec = "2",

    name = "ccache",
    namespace = "ccache",
    description = "Fast C/C++ compiler cache",
    homepage = "https://ccache.dev/",
    licenses = {"GPL-3.0-or-later"},
    repo = "https://github.com/ccache/ccache",

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"compiler", "build", "cpp", "cli", "tools"},
    keywords = {"ccache", "cache", "compiler", "c", "cpp", "build", "cli"},

    programs = {"ccache"},
    xvm_enable = true,

    -- Verified upstream release assets; no CN mirror has been verified.
    extensions = {
        autoupdate = {
            source = "https://github.com/ccache/ccache/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/ccache/ccache/releases/download/${tag}/ccache-${version}-linux-x86_64-musl-static.tar.gz",
                            aarch64 = "https://github.com/ccache/ccache/releases/download/${tag}/ccache-${version}-linux-aarch64-musl-static.tar.gz",
                        },
                        macosx = {
                            x86_64 = "https://github.com/ccache/ccache/releases/download/${tag}/ccache-${version}-darwin.tar.gz",
                            aarch64 = "https://github.com/ccache/ccache/releases/download/${tag}/ccache-${version}-darwin.tar.gz",
                        },
                        windows = {
                            x86_64 = "https://github.com/ccache/ccache/releases/download/${tag}/ccache-${version}-windows-x86_64.zip",
                            aarch64 = "https://github.com/ccache/ccache/releases/download/${tag}/ccache-${version}-windows-aarch64.zip",
                        },
                    },
                },
            },
        },
    },

    -- Linux x86_64 musl-static binary is static-pie linked (no DT_NEEDED / PT_INTERP).
    xpm = {
        linux = {
            source = {
                GLOBAL = "https://github.com/ccache/ccache/releases/download/v${version}/ccache-${version}-linux-${arch}-musl-static.tar.gz",
            },
            ["latest"] = { ref = "4.14.4" },
            ["4.14.4"] = {
                sha256 = {
                    x86_64 = "0bc8e7d2f7f23a9c31d824955d51e6b61eb4ffbe32ae2615696769d87c3a07a2",
                    aarch64 = "9d0232495e07dc10ba498b33a3650db339b8970ed022f254af6d8270250be490",
                },
            },
        },
        macosx = {
            source = {
                GLOBAL = "https://github.com/ccache/ccache/releases/download/v${version}/ccache-${version}-darwin.tar.gz",
            },
            ["latest"] = { ref = "4.14.4" },
            ["4.14.4"] = {
                sha256 = {
                    x86_64 = "de1429cbcd37d761c5b01153aa99f6f7df7b9a6796d0bd6661bea72782954c72",
                    aarch64 = "de1429cbcd37d761c5b01153aa99f6f7df7b9a6796d0bd6661bea72782954c72",
                },
            },
        },
        windows = {
            source = {
                GLOBAL = "https://github.com/ccache/ccache/releases/download/v${version}/ccache-${version}-windows-${arch}.zip",
            },
            ["latest"] = { ref = "4.14.4" },
            ["4.14.4"] = {
                sha256 = {
                    x86_64 = "e3084bd3660319dd27d561edb95e33a926b11ca1617985ea50ed8a2ec24fe80e",
                    aarch64 = "e69a95ddc9772eb14dda60fd1e0cbb7b4b16f8a92f130654139f7f3edebc2b15",
                },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.system")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

function installed()
    return payload.present({ "ccache", "LICENSE.md" })
        or payload.present({ "ccache.exe", "LICENSE.md" })
end

function install()
    local archive = tostring(pkginfo.install_file() or "")
    if archive == "" then
        error("ccache: install_file is empty")
    end

    local normalized = archive:gsub("\\", "/")
    local is_win = normalized:match("%.zip$") ~= nil
    local exe = is_win and "ccache.exe" or "ccache"
    local dir = pkginfo.install_dir()
    local basename = normalized:match("([^/]+)$") or normalized
    local stem = basename:gsub("%.tar%.gz$", ""):gsub("%.zip$", "")

    if is_win then
        payload.unpack{ extracted = { stem }, strip = 1 }
    else
        os.tryrm(dir)
        fs.mkdir_p(dir)
        local parent = normalized:match("^(.*)/[^/]+$") or "."
        local extracted = parent .. "/" .. stem
        if os.isfile(archive) then
            system.exec(string.format([[tar -xzf "%s" --strip-components=1 -C "%s"]], normalized, dir))
        elseif os.isdir(extracted) then
            os.mv(extracted, dir)
        else
            error("ccache: neither archive (" .. archive .. ") nor extracted directory (" .. extracted .. ") exists")
        end
        if os.isfile(dir .. "/" .. exe) then
            system.exec(string.format([[chmod +x "%s"]], dir .. "/" .. exe))
        end
    end

    payload.require({ exe, "LICENSE.md" })
    return true
end

function config()
    xvm.add("ccache", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("ccache")
    return true
end
