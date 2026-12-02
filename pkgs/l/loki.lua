-- Grafana's official stable release ZIP contains the standalone Loki server binary.
-- The per-asset hashes below are published in the release's SHA256SUMS manifest.
-- Updates are manual so the supported asset matrix stays reviewed against each stable manifest.
package = {
    spec = "2",
    name = "loki",
    description = "Horizontally scalable log aggregation server",
    homepage = "https://grafana.com/oss/loki/",
    authors = {"Grafana Labs"},
    licenses = {"AGPL-3.0-only"},
    repo = "https://github.com/grafana/loki",
    docs = "https://grafana.com/docs/loki/latest/",

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"observability", "logging", "server"},
    keywords = {"loki", "grafana", "logs", "logging", "observability"},
    programs = {"loki"},
    xvm_enable = true,

    xpm = {
        linux = {
            source = "https://github.com/grafana/loki/releases/download/v${version}/loki-linux-${arch_alias}.zip",
            ["latest"] = { ref = "3.7.11" },
            ["3.7.11"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "85063c20203a7c1f24c2eaab3b057ae088a849118a1ee7828351785ce195af79",
                    aarch64 = "d298898ecc1452337db75a5eef71250a541d1d18b8277730ce5987920ec8d1e3",
                },
            },
        },
        macosx = {
            source = "https://github.com/grafana/loki/releases/download/v${version}/loki-darwin-${arch_alias}.zip",
            ["latest"] = { ref = "3.7.11" },
            ["3.7.11"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "4325b0fad6d0421346bc07b438808e2e1000da6ed2b1407dd7f64b06f97ca0e7",
                    aarch64 = "2d5330e71528e27b05e455f1436692f1619cffd5e66945c02c8c4a6c2e9b7c41",
                },
            },
        },
        windows = {
            source = "https://github.com/grafana/loki/releases/download/v${version}/loki-windows-${arch_alias}.exe.zip",
            ["latest"] = { ref = "3.7.11" },
            ["3.7.11"] = {
                arch_alias = { x86_64 = "amd64" },
                sha256 = {
                    x86_64 = "25614f6ac51ffc596a699a77a37ebf6a814587565ea23eb2d4c49e3b7a71efbb",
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

local function archive_binary()
    local archive = tostring(pkginfo.install_file() or ""):gsub("\\", "/")
    return archive:match("([^/]+)%.zip$")
end

local function is_windows_archive(name)
    return name and name:match("^loki%-windows%-") ~= nil
end

local function installed_binary(name)
    return is_windows_archive(name) and "loki.exe" or "loki"
end

function installed()
    local binary = installed_binary(archive_binary())
    return os.isfile(pkginfo.install_dir() .. "/" .. binary)
end

function install()
    local archive = tostring(pkginfo.install_file() or "")
    local archived_binary = archive_binary()
    if not archived_binary then
        error("loki: expected an official ZIP release asset")
    end

    local dir = pkginfo.install_dir()
    local windows = is_windows_archive(archived_binary)
    local binary = installed_binary(archived_binary)
    os.tryrm(dir)
    fs.mkdir_p(dir)

    if windows then
        payload.unpack{}
    else
        system.exec(string.format('unzip -q -o "%s" -d "%s"', archive, dir))
    end

    local extracted = dir .. "/" .. archived_binary
    if not os.isfile(extracted) then
        error("loki: release archive did not contain " .. archived_binary)
    end
    if archived_binary ~= binary then
        os.mv(extracted, dir .. "/" .. binary)
    end
    if not windows then
        system.exec(string.format('chmod +x "%s/%s"', dir, binary))
    end

    return payload.require({binary})
end

function config()
    xvm.add("loki")
    return true
end

function uninstall()
    xvm.remove("loki")
    return true
end
