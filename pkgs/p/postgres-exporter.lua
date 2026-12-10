-- Official v0.21.1 archives contain the native executable, LICENSE and NOTICE
-- under one version/platform/architecture directory. All six archives were
-- checked against upstream sha256sums.txt and GitHub release asset digests.
-- Database connections and credentials remain user-managed; no service starts.
package = {
    spec = "2",
    name = "postgres-exporter",
    description = "Prometheus exporter for PostgreSQL server metrics",
    homepage = "https://github.com/prometheus-community/postgres_exporter",
    authors = {"The Prometheus Authors"},
    licenses = {"Apache-2.0"},
    repo = "https://github.com/prometheus-community/postgres_exporter",
    docs = "https://github.com/prometheus-community/postgres_exporter/tree/master/docs",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"monitoring", "metrics", "tools"},
    keywords = {"prometheus", "postgresql", "postgres", "exporter"},
    programs = {"postgres_exporter"},
    xvm_enable = true,
    extensions = {
        autoupdate = {
            source = "https://github.com/prometheus-community/postgres_exporter/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/prometheus-community/postgres_exporter/releases/download/${tag}/postgres_exporter-${version}.linux-amd64.tar.gz",
                        aarch64 = "https://github.com/prometheus-community/postgres_exporter/releases/download/${tag}/postgres_exporter-${version}.linux-arm64.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/prometheus-community/postgres_exporter/releases/download/${tag}/postgres_exporter-${version}.darwin-amd64.tar.gz",
                        aarch64 = "https://github.com/prometheus-community/postgres_exporter/releases/download/${tag}/postgres_exporter-${version}.darwin-arm64.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/prometheus-community/postgres_exporter/releases/download/${tag}/postgres_exporter-${version}.windows-amd64.zip",
                        aarch64 = "https://github.com/prometheus-community/postgres_exporter/releases/download/${tag}/postgres_exporter-${version}.windows-arm64.zip",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/prometheus-community/postgres_exporter/releases/download/v${version}/postgres_exporter-${version}.linux-${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.21.1" },
            ["0.21.1"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "02f316da4e9e409749d6f3b25102d3561cb408023110f3653f6514548926ff0c",
                    aarch64 = "a52fb28b0ae9975b75fb7eb55458941a5960ff05b16d9375816f9c7266c89828",
                },
            },
        },
        macosx = {
            source = "https://github.com/prometheus-community/postgres_exporter/releases/download/v${version}/postgres_exporter-${version}.darwin-${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.21.1" },
            ["0.21.1"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "490cfdcc2fb7f7df7520d0b4f49086aa96cca047f9fa90df95fbf947264e8bb2",
                    aarch64 = "666d8a6467b5bf6e84da4304f25c7c810ce22c7331f285391d08b34989061b6c",
                },
            },
        },
        windows = {
            source = "https://github.com/prometheus-community/postgres_exporter/releases/download/v${version}/postgres_exporter-${version}.windows-${arch_alias}.zip",
            ["latest"] = { ref = "0.21.1" },
            ["0.21.1"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "b5cf07925c236f7f5ee6123cc72786f5aacb1bda94ec64995f3b19ddaf8d67de",
                    aarch64 = "2a50b5e5392c4eccccd9b846f3fdcd950a8ec17af820afa77916998a1f826345",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local function required_files(exe)
    return {exe, "LICENSE", "NOTICE"}
end

function installed()
    return payload.present(required_files("postgres_exporter"))
        or payload.present(required_files("postgres_exporter.exe"))
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local extracted = archive:match("([^/]+)%.tar%.gz$") or archive:match("([^/]+)%.zip$")
    local exe = archive:match("%.zip$") and "postgres_exporter.exe" or "postgres_exporter"
    payload.unpack{ extracted = extracted, strip = 1 }
    return payload.require(required_files(exe))
end

function config()
    xvm.add("postgres-exporter", { type = "group" })
    xvm.add("postgres_exporter", {
        bindir = pkginfo.install_dir(),
        binding = "postgres-exporter@" .. pkginfo.version(),
    })
    return true
end

function uninstall()
    xvm.remove("postgres_exporter")
    xvm.remove("postgres-exporter")
    return true
end
