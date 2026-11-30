-- Official v2.7.0 archives: flat, architecture-named executables, normalized
-- to tun2socks[.exe]. Use baseline amd64, not the optional amd64-v3 builds.
-- All six SHA-256 digests were computed from downloads and matched GitHub's
-- release-asset digests. Both Linux executables are statically linked.
-- Manual updates: new releases require rechecking all six archives and names.
--
-- This package only installs the CLI. TUN devices, routes, DNS, privileges and
-- proxy configuration remain the user's responsibility; no tunnel is started.
-- Windows tunnel operation additionally needs the matching Wintun DLL from
-- https://www.wintun.net/ beside the installed executable (not bundled here).
-- Network setup generally requires administrator/root or suitable capabilities.
-- See https://github.com/xjasonlyu/tun2socks/wiki/Examples before use.

package = {
    spec = "2",
    name = "tun2socks",
    description = "User-space TUN-to-proxy networking powered by the gVisor TCP/IP stack",
    homepage = "https://github.com/xjasonlyu/tun2socks",
    authors = {"Jason Lyu and contributors"},
    maintainers = {"xjasonlyu"},
    licenses = {"MIT"},
    repo = "https://github.com/xjasonlyu/tun2socks",
    docs = "https://github.com/xjasonlyu/tun2socks/wiki",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "network"},
    keywords = {"tun2socks", "tun", "proxy", "socks", "gvisor"},
    programs = {"tun2socks"},
    xvm_enable = true,
    xpm = {
        linux = {
            source = "https://github.com/xjasonlyu/tun2socks/releases/download/v${version}/tun2socks-linux-${arch_alias}.zip",
            latest = {ref = "2.7.0"},
            ["2.7.0"] = {
                arch_alias = {x86_64 = "amd64", aarch64 = "arm64"},
                sha256 = {
                    x86_64 = "a612baa287a3b6de6221f74fd02b442a50888508227ecf51e1288a5ccbb77381",
                    aarch64 = "3931476c9cfa8fa236d23aeaf36767df0eb27cc11ecaab699faba57744450f49",
                },
            },
        },
        macosx = {
            source = "https://github.com/xjasonlyu/tun2socks/releases/download/v${version}/tun2socks-darwin-${arch_alias}.zip",
            latest = {ref = "2.7.0"},
            ["2.7.0"] = {
                arch_alias = {x86_64 = "amd64", aarch64 = "arm64"},
                sha256 = {
                    x86_64 = "6e654da8bab9ca1645862f0e251a69980e0966680713011feea7b1e5901b2a95",
                    aarch64 = "7c5ebfe2ffb60ecf6e958cc5bbf3e06e74b8b33575ffbb4ba4f6f785a647f1ad",
                },
            },
        },
        windows = {
            source = "https://github.com/xjasonlyu/tun2socks/releases/download/v${version}/tun2socks-windows-${arch_alias}.zip",
            latest = {ref = "2.7.0"},
            ["2.7.0"] = {
                arch_alias = {x86_64 = "amd64", aarch64 = "arm64"},
                sha256 = {
                    x86_64 = "c5d46e9452f6c9cc7c15ab9158d6d6a0169ceecd6bca019ce476b49337d2be43",
                    aarch64 = "74497771068da13f42921adfc540f2abb9ac822404582c8cbe34d30e8c0ea1f5",
                },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")
import("xim.pkgindex.shell")

function installed()
    return payload.present({"tun2socks"}) or payload.present({"tun2socks.exe"})
end

function install()
    local archive = tostring(pkginfo.install_file() or ""):gsub("\\", "/")
    local name = assert(archive:match("([^/]+)%.zip$"), "tun2socks: expected an official ZIP archive")
    local parent = archive:match("^(.*)/[^/]+$") or "."
    local is_win = name:match("^tun2socks%-windows%-") ~= nil
    local original = name .. (is_win and ".exe" or "")
    local exe = is_win and "tun2socks.exe" or "tun2socks"
    local dir = pkginfo.install_dir()

    if os.isfile(parent .. "/" .. original) then
        -- POSIX xlings pre-extracts flat ZIPs beside the downloaded archive.
        os.tryrm(dir)
        fs.mkdir_p(dir)
        os.mv(parent .. "/" .. original, dir .. "/" .. exe)
    else
        -- Windows ZIP extraction must use System32 bsdtar, not Git's GNU tar.
        payload.unpack{}
        payload.require({original})
        os.mv(dir .. "/" .. original, dir .. "/" .. exe)
    end
    payload.require({exe})
    if not is_win then shell.exec({"chmod", "+x", dir .. "/" .. exe}) end
    return true
end

function config()
    xvm.add("tun2socks", {bindir = pkginfo.install_dir()})
    return true
end

function uninstall()
    xvm.remove("tun2socks")
    return true
end
