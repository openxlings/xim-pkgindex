package = {
    spec = "2",
    name = "tailscale",
    description = "WireGuard-based mesh VPN client and daemon (manual userspace operation)",
    type = "package",
    licenses = {"BSD-3-Clause"},
    repo = "https://github.com/tailscale/tailscale",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    programs = {"tailscale", "tailscaled"},
    xvm_enable = true,
    ci = { mirror = true },

    xpm = {
        source = "https://pkgs.tailscale.com/stable/tailscale_${version}_${arch_alias}.tgz",
        linux = {
            ["latest"] = { ref = "1.104.7" },
            ["1.104.7"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "e56693ff74a64f2591b7e819c280635a100aae1ddfb0ef058fcd052b7cd8d16c",
                    aarch64 = "d6bed2720310b328b861f943d7b4016c5358a9bad60575eb51e8143b79068484",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local function required_files()
    return {
        "tailscale", "tailscaled",
        "systemd/tailscaled.service", "systemd/tailscaled.defaults",
        "systemd/tailscale-online.target", "systemd/tailscale-wait-online.service",
    }
end

function installed()
    return payload.present(required_files())
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local root = assert(archive:match("([^/]+)%.tgz$"), "tailscale: expected the vendor .tgz archive")
    payload.unpack{ extracted = root }
    return payload.require(required_files())
end

function config()
    xvm.add("tailscale", { bindir = pkginfo.install_dir() })
    xvm.add("tailscaled", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("tailscale")
    xvm.remove("tailscaled")
    return true
end
