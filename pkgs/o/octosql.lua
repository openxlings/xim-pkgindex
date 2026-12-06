-- Official v0.13.0 tarballs are flat: octosql[.exe], LICENSE, README.md.
package = {
    spec = "2",
    name = "octosql",
    description = "Query CSV, JSON and other data sources with SQL from the command line",
    homepage = "https://github.com/cube2222/octosql",
    repo = "https://github.com/cube2222/octosql",
    docs = "https://github.com/cube2222/octosql#readme",
    authors = {"cube2222", "OctoSQL contributors"},
    licenses = {"MPL-2.0"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "database"},
    keywords = {"sql", "csv", "json", "query", "analytics"},
    programs = {"octosql"},
    xvm_enable = true,
    ci = { mirror = true },

    extensions = {
        autoupdate = {
            source = "https://github.com/cube2222/octosql/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/cube2222/octosql/releases/download/${tag}/octosql_${version}_linux_amd64.tar.gz",
                            aarch64 = "https://github.com/cube2222/octosql/releases/download/${tag}/octosql_${version}_linux_arm64.tar.gz",
                        },
                        macosx = {
                            x86_64 = "https://github.com/cube2222/octosql/releases/download/${tag}/octosql_${version}_darwin_amd64.tar.gz",
                            aarch64 = "https://github.com/cube2222/octosql/releases/download/${tag}/octosql_${version}_darwin_arm64.tar.gz",
                        },
                        windows = {
                            x86_64 = "https://github.com/cube2222/octosql/releases/download/${tag}/octosql_${version}_windows_amd64.tar.gz",
                            aarch64 = "https://github.com/cube2222/octosql/releases/download/${tag}/octosql_${version}_windows_arm64.tar.gz",
                        },
                    },
                },
            },
        },
    },

    -- Verified against the upstream octosql_0.13.0_checksums.txt release asset.
    xpm = {
        linux = {
            source = "https://github.com/cube2222/octosql/releases/download/v${version}/octosql_${version}_linux_${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.13.0" },
            ["0.13.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "49963463c2dc515bedd7e9d77e0e75a394532102ce878caa097250a8260aa815",
                    aarch64 = "8455bc6f9f9164d4469b286bcb58921887e2fe9390e50195fa2f4ea45d85d235",
                },
            },
        },
        macosx = {
            source = "https://github.com/cube2222/octosql/releases/download/v${version}/octosql_${version}_darwin_${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.13.0" },
            ["0.13.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "70a3100f093147a3dfe360505bee1eed89c66924410298b5560c62b7e7d51591",
                    aarch64 = "994328eb8493562903148861eb09619adfbaa017866b599783847aed677c1fac",
                },
            },
        },
        windows = {
            source = "https://github.com/cube2222/octosql/releases/download/v${version}/octosql_${version}_windows_${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.13.0" },
            ["0.13.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "e87029a1e99a5ac20563d5bf803020a33b5416540d35f535a5be7bcd6cd04785",
                    aarch64 = "4736b55ed99f6d2504b408612bbcea9a0b9cc2f5853cefc0a8b70b56737010d5",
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
import("xim.pkgindex.winpath")

local function required_files(executable)
    return { executable, "LICENSE", "README.md" }
end

function installed()
    return payload.present(required_files("octosql"))
        or payload.present(required_files("octosql.exe"))
end

function install()
    local archive = tostring(pkginfo.install_file())
    local windows = archive:find("_windows_", 1, true) ~= nil
    local files = required_files(windows and "octosql.exe" or "octosql")
    local dir = pkginfo.install_dir()
    os.tryrm(dir)
    fs.mkdir_p(dir)
    if os.isfile(archive) then
        local tar = "tar"
        if windows then
            tar = winpath.native((os.getenv("SystemRoot") or "C:\\Windows") .. "/System32/tar.exe")
            archive = winpath.native(archive)
            dir = winpath.native(dir)
        end
        shell.exec({ tar, "-xzf", archive, "-C", dir })
    else
        -- Older clients leave flat extracted files beside the download.
        local parent = archive:gsub("\\", "/"):match("^(.*)/[^/]+$") or "."
        for _, file in ipairs(files) do
            if not os.isfile(parent .. "/" .. file) then
                error("octosql: missing extracted file " .. parent .. "/" .. file)
            end
            os.mv(parent .. "/" .. file, dir .. "/" .. file)
        end
    end
    return payload.require(files)
end

function config()
    xvm.add("octosql", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("octosql")
    return true
end
