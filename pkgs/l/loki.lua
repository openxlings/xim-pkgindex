-- Official server-only ZIPs contain a single platform-suffixed executable.
-- SHA256 values are from upstream v3.7.11/SHA256SUMS. No service is started;
-- users supply their own configuration and storage paths when running Loki.
-- Updates remain manual until the fixed updater's inspect/check is verified.
package = {
    spec = "2",
    name = "loki",
    description = "Grafana Loki horizontally scalable log aggregation server",
    homepage = "https://grafana.com/oss/loki/",
    repo = "https://github.com/grafana/loki",
    docs = "https://grafana.com/docs/loki/latest/",
    authors = { "Grafana Labs" },
    licenses = { "AGPL-3.0" },
    type = "package",
    archs = { "x86_64", "aarch64" },
    status = "stable",
    categories = { "monitoring", "server" },
    keywords = { "grafana", "loki", "logs", "observability", "logql" },
    programs = { "loki" },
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
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")
import("xim.pkgindex.shell")

local function required_files()
    return { os.getenv("OS") == "Windows_NT" and "loki.exe" or "loki" }
end

function installed()
    return payload.present(required_files())
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local stem = assert(archive:match("([^/]+)%.zip$"), "loki: expected an official ZIP archive")
    local parent = archive:match("^(.*)/[^/]+$") or "."
    local dir = pkginfo.install_dir()
    local files = required_files()
    local extracted = parent .. "/" .. stem
    if os.isfile(extracted) then
        -- POSIX clients extract the rootless ZIP's binary beside the archive.
        os.tryrm(dir)
        fs.mkdir_p(dir)
        os.mv(extracted, dir .. "/" .. files[1])
    else
        -- Windows ZIP extraction uses the shared helper's absolute system tar.
        payload.unpack{ extracted = stem }
        os.mv(dir .. "/" .. stem, dir .. "/" .. files[1])
    end
    if files[1] == "loki" then
        shell.exec({ "chmod", "+x", dir .. "/loki" })
    end
    return payload.require(files)
end

function config()
    xvm.add("loki", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("loki")
    return true
end
