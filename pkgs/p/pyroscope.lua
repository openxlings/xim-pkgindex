-- Official Pyroscope archives contain only pyroscope plus LICENSE, README and
-- CHANGELOG; profilecli is a separate upstream product/archive. No Windows
-- Pyroscope binary is published. Upstream amd64 builds require x86-64-v2.
-- Installation only registers the command: configuration, storage and starting
-- a server remain the user's responsibility. No service is installed or started.
package = {
    spec = "2",
    name = "pyroscope",
    description = "Grafana Pyroscope continuous profiling server and command-line application",
    homepage = "https://grafana.com/oss/pyroscope/",
    repo = "https://github.com/grafana/pyroscope",
    docs = "https://grafana.com/docs/pyroscope/latest/",
    authors = { "Grafana Labs" },
    licenses = { "AGPL-3.0" },
    type = "package",
    archs = { "x86_64", "aarch64" },
    status = "stable",
    categories = { "tools", "monitoring" },
    keywords = { "profiling", "observability", "grafana", "flamegraph" },
    programs = { "pyroscope" },
    xvm_enable = true,
    extensions = {
        autoupdate = {
            source = "https://github.com/grafana/pyroscope/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/grafana/pyroscope/releases/download/${tag}/pyroscope_${version}_linux_amd64.tar.gz",
                        aarch64 = "https://github.com/grafana/pyroscope/releases/download/${tag}/pyroscope_${version}_linux_arm64.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/grafana/pyroscope/releases/download/${tag}/pyroscope_${version}_darwin_amd64.tar.gz",
                        aarch64 = "https://github.com/grafana/pyroscope/releases/download/${tag}/pyroscope_${version}_darwin_arm64.tar.gz",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/grafana/pyroscope/releases/download/v${version}/pyroscope_${version}_linux_${arch_alias}.tar.gz",
            ["latest"] = { ref = "2.5.1" },
            ["2.5.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "9cc3a61d86c5884da3978eb47ba050bc317a15844b53fbd62229439b26b3cdb7",
                    aarch64 = "20e42642260eca117c274c76e6c32947beffcdb731dc308715b10b017e851821",
                },
            },
            ["2.5.1"] = {
                arch_alias = {
                    x86_64 = "amd64",
                    aarch64 = "arm64",
                },
                sha256 = {
                    x86_64 = "65182f7e2caf15ffd7ed6f3493343957f3ba77215cc8b7d5ab0b08dea49c31e8",
                    aarch64 = "edf8735cefb595723ecc469477e7f0ede90e87e7b30f9de3b40e3d5f7c20387e",
                },
            },
        },
        macosx = {
            source = "https://github.com/grafana/pyroscope/releases/download/v${version}/pyroscope_${version}_darwin_${arch_alias}.tar.gz",
            ["latest"] = { ref = "2.5.1" },
            ["2.5.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "a5d9d4e5daf8685521cb3372e3b4c102b22db3990eec23b3f8747062167aef9e",
                    aarch64 = "fb4b2a6a8aa0039f69d7f09f1ae8b7b13c7daff358bf19df0fac7def77d0448b",
                },
            },
            ["2.5.1"] = {
                arch_alias = {
                    x86_64 = "amd64",
                    aarch64 = "arm64",
                },
                sha256 = {
                    x86_64 = "4cd91c1e8d41deb4eac11bbd0624530adb876755f2927531c7cba42d60a72bc5",
                    aarch64 = "670e08bc5ceaec5f4b75899bc43c08488924c4b35fbee12a03cbc463a6baf1a9",
                },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local required_files = { "pyroscope", "LICENSE", "README.md", "CHANGELOG.md" }

function installed()
    return payload.present(required_files)
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local parent = archive:match("^(.*)/[^/]+$") or "."
    local dir = pkginfo.install_dir()
    -- These tarballs have no enclosing directory; the framework extracts their
    -- four files directly beside the archive, so payload.unpack is inapplicable.
    os.tryrm(dir)
    fs.mkdir_p(dir)
    for _, filename in ipairs(required_files) do
        os.mv(parent .. "/" .. filename, dir .. "/" .. filename)
    end
    return payload.require(required_files)
end

function config()
    xvm.add("pyroscope", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("pyroscope")
    return true
end
