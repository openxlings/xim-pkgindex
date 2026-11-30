-- node-exporter - Prometheus host metrics exporter.
--
-- Verified against prometheus/node_exporter v1.13.1 (2026-11-19). The
-- upstream release provides Linux and Darwin archives for x86_64 and aarch64;
-- all four archives contain node_exporter, LICENSE, and NOTICE beneath one
-- version/platform/architecture directory. Linux binaries are statically
-- linked Go ELFs, while Darwin binaries are standalone Mach-O executables.
-- SHA256 values below are from the official sha256sums.txt and were checked
-- against each downloaded archive.
package = {
    spec = "2",

    name = "node-exporter",
    description = "Prometheus exporter for hardware and OS metrics exposed by the host",
    homepage = "https://prometheus.io/docs/guides/node-exporter/",
    authors = {"The Prometheus Authors"},
    maintainers = {"https://github.com/prometheus/node_exporter/graphs/contributors"},
    licenses = {"Apache-2.0"},
    repo = "https://github.com/prometheus/node_exporter",
    docs = "https://github.com/prometheus/node_exporter/blob/master/README.md",


    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"monitoring", "metrics", "server", "tools"},
    keywords = {"prometheus", "node-exporter", "node_exporter", "monitoring", "metrics"},

    -- The package is named with the index's hyphenated convention, while the
    -- upstream executable (and its canonical xvm command) uses an underscore.
    programs = {"node_exporter"},
    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/prometheus/node_exporter/releases",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            x86_64 = "https://github.com/prometheus/node_exporter/releases/download/${tag}/node_exporter-${version}.linux-amd64.tar.gz",
                            aarch64 = "https://github.com/prometheus/node_exporter/releases/download/${tag}/node_exporter-${version}.linux-arm64.tar.gz",
                        },
                        macosx = {
                            x86_64 = "https://github.com/prometheus/node_exporter/releases/download/${tag}/node_exporter-${version}.darwin-amd64.tar.gz",
                            aarch64 = "https://github.com/prometheus/node_exporter/releases/download/${tag}/node_exporter-${version}.darwin-arm64.tar.gz",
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
                -- CN = the same bytes at gitcode.com/xlings-res/node-exporter
                GLOBAL = "https://github.com/prometheus/node_exporter/releases/download/v${version}/node_exporter-${version}.linux-${arch_alias}.tar.gz",
                CN = "https://gitcode.com/xlings-res/node-exporter/releases/download/${version}/node_exporter-${version}.linux-${arch_alias}.tar.gz",
            },
            ["latest"] = { ref = "1.13.1" },
            ["1.13.1"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "5c00c5234f1ee45900b25539a5a0ab82146a098c15c16a4ec3bc855b597a6477",
                    aarch64 = "96d82b3b261803f89815b325601cbbc58f49cd8265617bfde1527211934bdd48",
                },
                revision = 1,
            },
        },
        macosx = {
            source = {
                -- CN = the same bytes at gitcode.com/xlings-res/node-exporter
                GLOBAL = "https://github.com/prometheus/node_exporter/releases/download/v${version}/node_exporter-${version}.darwin-${arch_alias}.tar.gz",
                CN = "https://gitcode.com/xlings-res/node-exporter/releases/download/${version}/node_exporter-${version}.darwin-${arch_alias}.tar.gz",
            },
            ["latest"] = { ref = "1.13.1" },
            ["1.13.1"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "1357fc8860ac45263678965876dd2827ab5d0a60d7ba41f086cdf102387810f1",
                    aarch64 = "41e8a4bd89901f4da6d31780a126ee7e128c93de09346dcbd7baa4ae168b1f32",
                },
                revision = 1,
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local function required_files()
    return {"node_exporter", "LICENSE", "NOTICE"}
end

function installed()
    return payload.present(required_files())
end

function install()
    local archive = tostring(pkginfo.install_file() or "")
    local normalized = archive:gsub("\\\\", "/")
    local filename = normalized:match("([^/]+)$") or ""
    local stem = filename:gsub("%.tar%.gz$", "")
    if stem == "" then
        error("node-exporter: cannot derive extracted directory from " .. archive)
    end

    payload.unpack{extracted = stem, strip = 1}
    payload.require(required_files())
    return true
end

function config()
    local bindir = pkginfo.install_dir()
    local binding = package.name .. "@" .. pkginfo.version()
    -- The package name has no matching upstream executable. Keep it as a
    -- group so xvm can track/remove the package without creating a fake
    -- node-exporter shim; expose the real canonical node_exporter command.
    xvm.add(package.name, {type = "group"})
    xvm.add("node_exporter", {bindir = bindir, binding = binding})
    return true
end

function uninstall()
    xvm.remove("node_exporter")
    xvm.remove(package.name)
    return true
end
