-- Portable Gogs distribution; installation does not start a web server, run
-- the bundled service scripts, or create configuration/data directories.
-- Templates, public assets and default configuration are embedded upstream.
-- Keep the complete gogs/ archive tree, including licenses and support files.
-- macOS and Windows aarch64 binaries exist upstream, but are not declared:
-- xim:git currently has no matching provider, and host Git is not a fallback.
package = {
    spec = "2",
    name = "gogs",
    description = "A painless self-hosted Git service",
    homepage = "https://gogs.io",
    repo = "https://github.com/gogs/gogs",
    docs = "https://gogs.io/docs",
    maintainers = {"gogs"},
    licenses = {"MIT"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"git", "server"},
    keywords = {"gogs", "git", "self-hosted"},
    programs = {"gogs"},
    xvm_enable = true,
    extensions = {
        autoupdate = {
            source = "https://github.com/gogs/gogs/releases",
            resources = { GLOBAL = { required = true, url = {
                linux = {
                    x86_64 = "https://github.com/gogs/gogs/releases/download/${tag}/gogs_${tag}_linux_amd64.tar.gz",
                    aarch64 = "https://github.com/gogs/gogs/releases/download/${tag}/gogs_${tag}_linux_arm64.tar.gz",
                },
                windows = {
                    x86_64 = "https://github.com/gogs/gogs/releases/download/${tag}/gogs_${tag}_windows_amd64.zip",
                },
            } } },
        },
    },
    xpm = {
        linux = {
            deps = { runtime = {"xim:git"} },
            source = "https://github.com/gogs/gogs/releases/download/v${version}/gogs_v${version}_linux_${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.14.4" },
            ["0.14.4"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "9ee864cb64688daf3b73cb1ea4b8e871ecf55b0630a50e12918de5ac19b258d0",
                    aarch64 = "4037dc2173ca3a3bfa69caf6390264822dc5a58fda8688911b937e90d08afbe8",
                },
            },
        },
        windows = {
            deps = { runtime = {"xim:git"} },
            source = "https://github.com/gogs/gogs/releases/download/v${version}/gogs_v${version}_windows_${arch_alias}.zip",
            ["latest"] = { ref = "0.14.4" },
            ["0.14.4"] = {
                arch_alias = { x86_64 = "amd64" },
                sha256 = {
                    x86_64 = "8018036e35f8a46d441d7cf3fce8f3d37470b4ea0d96871172e519946d7a287a",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")
import("xim.pkgindex.shell")

local function required_files(exe)
    return { exe, "LICENSE", "README.md", "README_ZH.md", "scripts/mysql.sql" }
end

function installed()
    return payload.present(required_files("gogs"))
        or payload.present(required_files("gogs.exe"))
end

function install()
    local archive = tostring(pkginfo.install_file() or "")
    local exe = archive:find("_windows_", 1, true) and "gogs.exe" or "gogs"
    payload.unpack{ extracted = "gogs", strip = 1 }
    payload.require(required_files(exe))
    if exe == "gogs" then
        shell.exec({ "chmod", "+x", pkginfo.install_dir() .. "/" .. exe })
    end
    return true
end

function config()
    xvm.add("gogs", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("gogs")
    return true
end
