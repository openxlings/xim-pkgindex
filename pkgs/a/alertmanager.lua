-- Prometheus Alertmanager and amtool, distributed as official upstream archives.
package = {
    spec = "2",
    name = "alertmanager",
    description = "Prometheus Alertmanager for handling alerts and alert routing",
    homepage = "https://prometheus.io/docs/alerting/latest/alertmanager/",
    repo = "https://github.com/prometheus/alertmanager",
    docs = "https://github.com/prometheus/alertmanager",
    authors = {"The Prometheus Authors"},
    licenses = {"Apache-2.0"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"monitoring", "observability", "network", "tools"},
    keywords = {"prometheus", "alertmanager", "alerts", "amtool"},
    programs = {"alertmanager", "amtool"},
    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/prometheus/alertmanager/releases",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            x86_64 = "https://github.com/prometheus/alertmanager/releases/download/${tag}/alertmanager-${version}.linux-amd64.tar.gz",
                            aarch64 = "https://github.com/prometheus/alertmanager/releases/download/${tag}/alertmanager-${version}.linux-arm64.tar.gz",
                        },
                        macosx = {
                            x86_64 = "https://github.com/prometheus/alertmanager/releases/download/${tag}/alertmanager-${version}.darwin-amd64.tar.gz",
                            aarch64 = "https://github.com/prometheus/alertmanager/releases/download/${tag}/alertmanager-${version}.darwin-arm64.tar.gz",
                        },
                        windows = {
                            x86_64 = "https://github.com/prometheus/alertmanager/releases/download/${tag}/alertmanager-${version}.windows-amd64.zip",
                            aarch64 = "https://github.com/prometheus/alertmanager/releases/download/${tag}/alertmanager-${version}.windows-arm64.zip",
                        },
                    },
                    required = true,
                },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/prometheus/alertmanager/releases/download/v${version}/alertmanager-${version}.linux-${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.35.1" },
            ["0.35.1"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "626bb9ae4486e14044705a6d6a0394f2ad8e3bf40df918f18f15b3d3775aa069",
                    aarch64 = "780c75de6941bcb31f2663679d190c9b62a714f5de5fb1e449213b4240e1279c",
                },
            },
        },
        macosx = {
            source = "https://github.com/prometheus/alertmanager/releases/download/v${version}/alertmanager-${version}.darwin-${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.35.1" },
            ["0.35.1"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "cf13ed90ced6bbde4d5d4ada0dfe43a71a6c12eff4065755492826468b0d396a",
                    aarch64 = "c4d75dabccde271a4cb9d1df07386776070c0c60bc4e3e9888278067bba43455",
                },
            },
        },
        windows = {
            source = "https://github.com/prometheus/alertmanager/releases/download/v${version}/alertmanager-${version}.windows-${arch_alias}.zip",
            ["latest"] = { ref = "0.35.1" },
            ["0.35.1"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "89deab50f465f3d7eb79f392d87493ac1972c6ffdefe617c0699458af933cfcf",
                    aarch64 = "c0923b75cda2834edba3d301fbf5c043b9f089fdaabe1c965f1bfadb81c4a0aa",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local PROGRAMS = {"alertmanager", "amtool"}

local function required_files()
    local suffix = os.getenv("OS") == "Windows_NT" and ".exe" or ""
    return {
        "alertmanager" .. suffix,
        "amtool" .. suffix,
        "alertmanager.yml",
        "LICENSE",
        "NOTICE",
    }
end

function installed()
    return payload.present(required_files())
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local extracted = archive:match("([^/]+)$")
                      :gsub("%.tar%.gz$", "")
                      :gsub("%.zip$", "")
    payload.unpack{ extracted = extracted }
    payload.require(required_files())
    return true
end

function config()
    for _, program in ipairs(PROGRAMS) do
        xvm.add(program, { bindir = pkginfo.install_dir() })
    end
    return true
end

function uninstall()
    for _, program in ipairs(PROGRAMS) do
        xvm.remove(program)
    end
    return true
end
