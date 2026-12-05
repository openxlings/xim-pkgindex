-- Official v1.2.3 ZIPs: all five archive SHA256 values match GitHub release
-- asset digests. Each has one asset-named root with the executable, LICENSE,
-- README.md and config.json.sample. The sample is never activated or copied home.
package = {
    spec = "2",
    name = "trdsql",
    description = "Execute SQL queries on CSV, TSV, JSON, YAML and other text files",
    homepage = "https://github.com/noborus/trdsql",
    repo = "https://github.com/noborus/trdsql",
    docs = "https://github.com/noborus/trdsql#usage",
    authors = {"Noboru Saito"},
    licenses = {"MIT"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "database"},
    keywords = {"sql", "csv", "tsv", "json", "query"},
    programs = {"trdsql"},
    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/noborus/trdsql/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/noborus/trdsql/releases/download/${tag}/trdsql_v${version}_linux_amd64.zip",
                            aarch64 = "https://github.com/noborus/trdsql/releases/download/${tag}/trdsql_v${version}_linux_arm64.zip",
                        },
                        macosx = {
                            x86_64 = "https://github.com/noborus/trdsql/releases/download/${tag}/trdsql_v${version}_darwin_amd64.zip",
                            aarch64 = "https://github.com/noborus/trdsql/releases/download/${tag}/trdsql_v${version}_darwin_arm64.zip",
                        },
                        windows = {
                            x86_64 = "https://github.com/noborus/trdsql/releases/download/${tag}/trdsql_v${version}_windows_amd64.zip",
                        },
                    },
                },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/noborus/trdsql/releases/download/v${version}/trdsql_v${version}_linux_${arch_alias}.zip",
            deps = { runtime = { "xim:glibc@>=2.38" } },
            ["latest"] = { ref = "1.2.3" },
            ["1.2.3"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "812d1e81f98b6a8b6e7c5f1d8ef8e451d6ea75a14bd8a72c1c2334d7c78d9305",
                    aarch64 = "a59aadf13ffaf2795893119424ad5991155f993515238b29aedebb1f225ba435",
                },
            },
        },
        macosx = {
            source = "https://github.com/noborus/trdsql/releases/download/v${version}/trdsql_v${version}_darwin_${arch_alias}.zip",
            ["latest"] = { ref = "1.2.3" },
            ["1.2.3"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "d9c9fff2c12cf283cea92146b477dd1b3b4f4453c770706faa2c796a4caaa8a9",
                    aarch64 = "47dae0df39a41738cedaf29f035c93e1b719b8f72baad7c64ba7d16a167aeb80",
                },
            },
        },
        windows = {
            source = "https://github.com/noborus/trdsql/releases/download/v${version}/trdsql_v${version}_windows_${arch_alias}.zip",
            ["latest"] = { ref = "1.2.3" },
            ["1.2.3"] = {
                arch_alias = { x86_64 = "amd64" },
                sha256 = {
                    x86_64 = "03d6aa5a593511e8c0a75eb235a161aa8305f5ab2b1b1ac039ed800cab27d823",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.system")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local function required_files(exe)
    return {exe, "LICENSE", "README.md", "config.json.sample"}
end

function installed()
    return payload.present(required_files("trdsql"))
        or payload.present(required_files("trdsql.exe"))
end

function install()
    local archive = tostring(pkginfo.install_file() or ""):gsub("\\", "/")
    local root = archive:match("([^/]+)%.zip$")
    if not root then error("trdsql: expected an official ZIP archive") end
    local windows = root:match("_windows_") ~= nil
    local exe = windows and "trdsql.exe" or "trdsql"
    payload.unpack{ extracted = root, strip = 1 }
    if not windows then
        system.exec(string.format('chmod +x "%s"', pkginfo.install_dir() .. "/" .. exe))
    end
    payload.require(required_files(exe))
    return true
end

function config()
    xvm.add("trdsql", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("trdsql")
    return true
end
