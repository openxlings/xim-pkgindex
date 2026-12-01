-- Upstream ZIPs contain one platform-suffixed executable, without .exe even
-- on Windows. Normalize it to the public command name after unpacking.
package = {
    spec = "2",
    name = "pgweb",
    description = "Cross-platform PostgreSQL database browser with a web interface",
    homepage = "https://sosedoff.github.io/pgweb/",
    repo = "https://github.com/sosedoff/pgweb",
    docs = "https://github.com/sosedoff/pgweb/wiki",
    authors = { "Dan Sosedoff" },
    licenses = { "MIT" },
    type = "package",
    archs = { "x86_64", "aarch64" },
    status = "stable",
    categories = { "tools", "database" },
    keywords = { "postgresql", "postgres", "database", "browser" },
    programs = { "pgweb" },
    xvm_enable = true,
    extensions = {
        autoupdate = {
            source = "https://github.com/sosedoff/pgweb/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/sosedoff/pgweb/releases/download/${tag}/pgweb_linux_amd64.zip",
                        aarch64 = "https://github.com/sosedoff/pgweb/releases/download/${tag}/pgweb_linux_arm64.zip",
                    },
                    macosx = {
                        x86_64 = "https://github.com/sosedoff/pgweb/releases/download/${tag}/pgweb_darwin_amd64.zip",
                        aarch64 = "https://github.com/sosedoff/pgweb/releases/download/${tag}/pgweb_darwin_arm64.zip",
                    },
                    windows = {
                        x86_64 = "https://github.com/sosedoff/pgweb/releases/download/${tag}/pgweb_windows_amd64.zip",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/sosedoff/pgweb/releases/download/v${version}/pgweb_linux_${arch_alias}.zip",
            ["latest"] = { ref = "0.17.0" },
            ["0.17.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "042b70755a0ad0443ff91fe1116b89472da3b841122064942d8024297d4af9ad",
                    aarch64 = "945cb05ed683e802274369f161afbb644947f9087184e4e52e9b2725f2c622e0",
                },
            },
        },
        macosx = {
            source = "https://github.com/sosedoff/pgweb/releases/download/v${version}/pgweb_darwin_${arch_alias}.zip",
            ["latest"] = { ref = "0.17.0" },
            ["0.17.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "da73e100ce78288c04b84e225503763b8841383e52981e5196f87e00c3440287",
                    aarch64 = "508bc6f173355503a8d98b263120e1297f7e34be3b482647098d08569a30455a",
                },
            },
        },
        windows = {
            source = "https://github.com/sosedoff/pgweb/releases/download/v${version}/pgweb_windows_${arch_alias}.zip",
            ["latest"] = { ref = "0.17.0" },
            ["0.17.0"] = {
                arch_alias = { x86_64 = "amd64" },
                sha256 = {
                    x86_64 = "7471bb79175549622f90877f5aec69c20ec014b3d4b3df288c1121f8775728bc",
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
    return { os.getenv("OS") == "Windows_NT" and "pgweb.exe" or "pgweb" }
end

function installed()
    return payload.present(required_files())
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local stem = assert(archive:match("([^/]+)%.zip$"), "pgweb: expected an official ZIP archive")
    local files = required_files()
    local dir = pkginfo.install_dir()
    local parent = archive:match("^(.*)/[^/]+$") or "."
    local extracted = parent .. "/" .. stem
    if os.isfile(extracted) then
        -- POSIX clients leave the rootless ZIP's executable beside the archive.
        os.tryrm(dir)
        fs.mkdir_p(dir)
        os.mv(extracted, dir .. "/" .. files[1])
    else
        -- Windows uses payload's absolute System32 tar; directory extractions
        -- from other clients are accepted by the same shared helper.
        payload.unpack{ extracted = stem }
        os.mv(dir .. "/" .. stem, dir .. "/" .. files[1])
    end
    if files[1] == "pgweb" then
        shell.exec({ "chmod", "+x", dir .. "/pgweb" })
    end
    return payload.require(files)
end

function config()
    xvm.add("pgweb", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("pgweb")
    return true
end
