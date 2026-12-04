-- Pushgateway: Prometheus-compatible service for receiving pushed metrics.
--
-- The package keeps the unmodified upstream binary and LICENSE/NOTICE payload.
-- Installation only unpacks the selected release archive and registers the
-- executable with xvm; it does not start a service or create a data store.
-- SHA256 values are from upstream v1.11.4/sha256sums.txt and were checked
-- against each downloaded Linux, Darwin, and Windows archive.
package = {
    spec = "2",

    name = "pushgateway",
    description = "Prometheus push-based metrics gateway",
    homepage = "https://prometheus.io/docs/practices/pushing/",
    authors = {"The Prometheus Authors"},
    maintainers = {"https://github.com/prometheus/pushgateway/graphs/contributors"},
    licenses = {"Apache-2.0"},
    repo = "https://github.com/prometheus/pushgateway",
    docs = "https://github.com/prometheus/pushgateway/blob/main/README.md",

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"monitoring", "server", "tools"},
    keywords = {"prometheus", "pushgateway", "metrics", "monitoring"},

    programs = {"pushgateway"},
    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/prometheus/pushgateway/releases",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            x86_64 = "https://github.com/prometheus/pushgateway/releases/download/${tag}/pushgateway-${version}.linux-amd64.tar.gz",
                            aarch64 = "https://github.com/prometheus/pushgateway/releases/download/${tag}/pushgateway-${version}.linux-arm64.tar.gz",
                        },
                        macosx = {
                            x86_64 = "https://github.com/prometheus/pushgateway/releases/download/${tag}/pushgateway-${version}.darwin-amd64.tar.gz",
                            aarch64 = "https://github.com/prometheus/pushgateway/releases/download/${tag}/pushgateway-${version}.darwin-arm64.tar.gz",
                        },
                        windows = {
                            x86_64 = "https://github.com/prometheus/pushgateway/releases/download/${tag}/pushgateway-${version}.windows-amd64.zip",
                            aarch64 = "https://github.com/prometheus/pushgateway/releases/download/${tag}/pushgateway-${version}.windows-arm64.zip",
                        },
                    },
                    required = true,
                },
            },
        },
    },

    xpm = {
        linux = {
            source = {
                -- CN = the same bytes at gitcode.com/xlings-res/pushgateway
                GLOBAL = "https://github.com/prometheus/pushgateway/releases/download/v${version}/pushgateway-${version}.linux-${arch_alias}.tar.gz",
                CN = "https://gitcode.com/xlings-res/pushgateway/releases/download/${version}/pushgateway-${version}.linux-${arch_alias}.tar.gz",
            },
            ["latest"] = { ref = "1.11.4" },
            ["1.11.4"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "e6d631d1f511ce386de2dcbc3bd18a7165d8117588f2aefea15e89cf794751b3",
                    aarch64 = "022adcb52b919a800a5deeefb19533d6f3a76decd86af424197ccd5f1448e81d",
                },
                revision = 1,
            },
        },
        macosx = {
            source = {
                -- CN = the same bytes at gitcode.com/xlings-res/pushgateway
                GLOBAL = "https://github.com/prometheus/pushgateway/releases/download/v${version}/pushgateway-${version}.darwin-${arch_alias}.tar.gz",
                CN = "https://gitcode.com/xlings-res/pushgateway/releases/download/${version}/pushgateway-${version}.darwin-${arch_alias}.tar.gz",
            },
            ["latest"] = { ref = "1.11.4" },
            ["1.11.4"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "fb8367fdf97df4a53df6e1508e07e4f8f747184f1c1b6325d2884b8c64d6e979",
                    aarch64 = "ea2f59f76ba498268efb0b8d6fb0aa0bf428ee74e24301531b30e9eed5222041",
                },
                revision = 1,
            },
        },
        windows = {
            source = {
                -- CN = the same bytes at gitcode.com/xlings-res/pushgateway
                GLOBAL = "https://github.com/prometheus/pushgateway/releases/download/v${version}/pushgateway-${version}.windows-${arch_alias}.zip",
                CN = "https://gitcode.com/xlings-res/pushgateway/releases/download/${version}/pushgateway-${version}.windows-${arch_alias}.zip",
            },
            ["latest"] = { ref = "1.11.4" },
            ["1.11.4"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "9fd7400d856ffbd4d8bf93bbdc4297e0ad331fc7159aa371dc2687c6d19ca7ff",
                    aarch64 = "e0d3b48cd751d600dbedbce721a08177848e3101a75faf17a5eee3391f690153",
                },
                revision = 1,
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local function required_files(ext)
    return { "pushgateway" .. ext, "LICENSE", "NOTICE" }
end

function installed()
    return payload.present(required_files("")) or payload.present(required_files(".exe"))
end

function install()
    local prefix = "pushgateway-" .. pkginfo.version() .. "."
    payload.unpack{
        extracted = {
            prefix .. "linux-amd64", prefix .. "linux-arm64",
            prefix .. "darwin-amd64", prefix .. "darwin-arm64",
            prefix .. "windows-amd64", prefix .. "windows-arm64",
        },
        strip = 1,
    }
    local ext = tostring(pkginfo.install_file()):match("%.zip$") and ".exe" or ""
    payload.require(required_files(ext))
    return true
end

function config()
    xvm.add("pushgateway", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("pushgateway")
    return true
end
