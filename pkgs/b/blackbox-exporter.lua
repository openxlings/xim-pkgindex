-- Official archives retain blackbox.yml, LICENSE and NOTICE beside the binary.
-- The example config is not installed into the user's working directory: pass
-- --config.file=<install-dir>/blackbox.yml, or copy and edit it elsewhere.
package = {
    spec = "2",
    name = "blackbox-exporter",
    description = "Prometheus blackbox probing exporter for HTTP, HTTPS, DNS, TCP, ICMP and gRPC",
    homepage = "https://github.com/prometheus/blackbox_exporter",
    authors = {"The Prometheus Authors"},
    licenses = {"Apache-2.0"},
    repo = "https://github.com/prometheus/blackbox_exporter",
    docs = "https://github.com/prometheus/blackbox_exporter#configuration",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "network"},
    keywords = {"prometheus", "monitoring", "probe", "blackbox"},
    programs = {"blackbox_exporter"},
    xvm_enable = true,
    extensions = {
        autoupdate = {
            source = "https://github.com/prometheus/blackbox_exporter/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/prometheus/blackbox_exporter/releases/download/${tag}/blackbox_exporter-${version}.linux-amd64.tar.gz",
                        aarch64 = "https://github.com/prometheus/blackbox_exporter/releases/download/${tag}/blackbox_exporter-${version}.linux-arm64.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/prometheus/blackbox_exporter/releases/download/${tag}/blackbox_exporter-${version}.darwin-amd64.tar.gz",
                        aarch64 = "https://github.com/prometheus/blackbox_exporter/releases/download/${tag}/blackbox_exporter-${version}.darwin-arm64.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/prometheus/blackbox_exporter/releases/download/${tag}/blackbox_exporter-${version}.windows-amd64.zip",
                        aarch64 = "https://github.com/prometheus/blackbox_exporter/releases/download/${tag}/blackbox_exporter-${version}.windows-arm64.zip",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/prometheus/blackbox_exporter/releases/download/v${version}/blackbox_exporter-${version}.linux-${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.29.1" },
            ["0.29.1"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "b82b81839e6317e84fdd367f46d7ddd3b773fa09cbe2e3d5633a59171d741e76",
                    aarch64 = "c597b0d442c02c0f2c8f691cbc7784216c786fada28f300c7b914e1f94523834",
                },
            },
        },
        macosx = {
            source = "https://github.com/prometheus/blackbox_exporter/releases/download/v${version}/blackbox_exporter-${version}.darwin-${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.29.1" },
            ["0.29.1"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "bcee83ca8d5fdf6d9d80eac9cc6bc959304fdc30f60e1c7415ca25f84e7650b5",
                    aarch64 = "c47f7e5cd01fe105daab389a743b11b059bf5624ffeefa77b722586bbb0f30ab",
                },
            },
        },
        windows = {
            source = "https://github.com/prometheus/blackbox_exporter/releases/download/v${version}/blackbox_exporter-${version}.windows-${arch_alias}.zip",
            ["latest"] = { ref = "0.29.1" },
            ["0.29.1"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "d997412c28d6a8949eb1880197c77f7b6dc887915ae0303c4e48f674a54f7081",
                    aarch64 = "c84703f372e65cf3f0cdf7626a204f3588846f229ad20630fde1bd049b44ecb9",
                },
            },
        },
    },
}

import("xim.libxpkg.log")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local function required_files(exe)
    return {exe, "blackbox.yml", "LICENSE", "NOTICE"}
end

function installed()
    return payload.present(required_files("blackbox_exporter"))
        or payload.present(required_files("blackbox_exporter.exe"))
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local extracted = archive:match("([^/]+)%.tar%.gz$") or archive:match("([^/]+)%.zip$")
    local exe = archive:match("%.zip$") and "blackbox_exporter.exe" or "blackbox_exporter"
    payload.unpack{ extracted = extracted, strip = 1 }
    return payload.require(required_files(exe))
end

function config()
    xvm.add("blackbox-exporter", { type = "group" })
    xvm.add("blackbox_exporter", {
        bindir = pkginfo.install_dir(),
        binding = "blackbox-exporter@" .. pkginfo.version(),
    })
    log.info("Example config: %s/blackbox.yml; pass --config.file explicitly or copy it to your own configuration directory", pkginfo.install_dir())
    return true
end

function uninstall()
    xvm.remove("blackbox_exporter")
    xvm.remove("blackbox-exporter")
    return true
end
