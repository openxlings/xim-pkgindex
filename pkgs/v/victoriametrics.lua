-- Community single-node VictoriaMetrics only; no enterprise/cluster/vmutils.
-- Archive SHA256 values match both the official GitHub asset digests and the
-- archive entries in v1.157.0/*_checksums.txt (not the executable entries).
-- Preserve upstream filenames and expose the portable command victoriametrics.
package = {
    spec = "2",
    name = "victoriametrics",
    description = "Fast, resource-efficient single-node time series database",
    homepage = "https://victoriametrics.com/",
    authors = {"VictoriaMetrics"},
    maintainers = {"https://github.com/VictoriaMetrics/VictoriaMetrics/graphs/contributors"},
    licenses = {"Apache-2.0"},
    repo = "https://github.com/VictoriaMetrics/VictoriaMetrics",
    docs = "https://docs.victoriametrics.com/victoriametrics/single-server-victoriametrics/",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"database", "monitoring", "server"},
    keywords = {"metrics", "prometheus", "timeseries", "tsdb", "metricsql"},
    programs = {"victoriametrics"},
    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/VictoriaMetrics/VictoriaMetrics/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/VictoriaMetrics/VictoriaMetrics/releases/download/${tag}/victoria-metrics-linux-amd64-${tag}.tar.gz",
                            aarch64 = "https://github.com/VictoriaMetrics/VictoriaMetrics/releases/download/${tag}/victoria-metrics-linux-arm64-${tag}.tar.gz",
                        },
                        macosx = {
                            x86_64 = "https://github.com/VictoriaMetrics/VictoriaMetrics/releases/download/${tag}/victoria-metrics-darwin-amd64-${tag}.tar.gz",
                            aarch64 = "https://github.com/VictoriaMetrics/VictoriaMetrics/releases/download/${tag}/victoria-metrics-darwin-arm64-${tag}.tar.gz",
                        },
                        windows = {
                            x86_64 = "https://github.com/VictoriaMetrics/VictoriaMetrics/releases/download/${tag}/victoria-metrics-windows-amd64-${tag}.zip",
                            aarch64 = "https://github.com/VictoriaMetrics/VictoriaMetrics/releases/download/${tag}/victoria-metrics-windows-arm64-${tag}.zip",
                        },
                    },
                },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/VictoriaMetrics/VictoriaMetrics/releases/download/v${version}/victoria-metrics-linux-${arch_alias}-v${version}.tar.gz",
            ["latest"] = { ref = "1.157.0" },
            ["1.157.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "7b31192da6cf805b8b9244a904b022948e8022a067a822c30cb9f94600d0c387",
                    aarch64 = "e5368dec72d212dcb2b994345ab872245299000d37197f723123e63a50e573b5",
                },
            },
        },
        macosx = {
            source = "https://github.com/VictoriaMetrics/VictoriaMetrics/releases/download/v${version}/victoria-metrics-darwin-${arch_alias}-v${version}.tar.gz",
            ["latest"] = { ref = "1.157.0" },
            ["1.157.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "a6213f9bb8eae0f8cbad836463157d11c7255798961aa8a8aa86a8e8ab429ea5",
                    aarch64 = "60668b73d3869ee33973ffa0b22a9266dea4aed5299fe23b569ec68446543987",
                },
            },
        },
        windows = {
            source = "https://github.com/VictoriaMetrics/VictoriaMetrics/releases/download/v${version}/victoria-metrics-windows-${arch_alias}-v${version}.zip",
            ["latest"] = { ref = "1.157.0" },
            ["1.157.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "c3728116be3ecea8af52c7ff88be5d0056d3a6fe05827526d5d3a6a26d0a734e",
                    aarch64 = "41d702779826254a0ec937c8bcbe3c6e234ca7802392f33f6ecf54e22ef3ef7b",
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

local function executable()
    for _, name in ipairs({"victoria-metrics-prod", "victoria-metrics-windows-amd64-prod.exe", "victoria-metrics-windows-arm64-prod.exe"}) do
        if os.isfile(pkginfo.install_dir() .. "/" .. name) then return name end
    end
end

function installed()
    return executable() ~= nil
end

function install()
    local archive = tostring(pkginfo.install_file())
    local dir = pkginfo.install_dir()
    local is_win = archive:match("%.zip$") ~= nil
    local exe = "victoria-metrics-prod"
    if is_win then
        local arch = assert(archive:match("windows%-(%w+)%-v"), "victoriametrics: unknown Windows archive")
        exe = "victoria-metrics-windows-" .. arch .. "-prod.exe"
        payload.unpack{}
    else
        os.tryrm(dir)
        fs.mkdir_p(dir)
        shell.exec({"tar", "-xzf", archive, "-C", dir})
        shell.exec({"chmod", "+x", dir .. "/" .. exe})
    end
    payload.require({exe})
    return true
end

function config()
    xvm.add("victoriametrics", {
        bindir = pkginfo.install_dir(),
        alias = assert(executable(), "victoriametrics: missing single-node executable"),
    })
    return true
end

function uninstall()
    xvm.remove("victoriametrics")
    return true
end
