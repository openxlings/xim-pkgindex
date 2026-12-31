-- Gitea - self-hosted Git service (https://github.com/go-gitea/gitea).
--
-- Verified 2026-11-29: v28.4.0 is the latest stable GitHub release (published
-- 2026-11-15; 59,351 repository stars). SHA256 values match the official
-- release API asset digests and the upstream .sha256 sidecars.
--
-- This recipe supports Linux x86_64/aarch64 and Windows x86_64. The upstream
-- also publishes macOS and Windows ARM64 binaries, but this index's Git
-- runtime dependency has no corresponding macOS or Windows ARM64 resources.
-- Git is required at runtime for Gitea's repository operations, so those
-- upstream binaries are intentionally not advertised without a closed runtime.
package = {
    spec = "2",

    name = "gitea",
    description = "A painless, self-hosted Git service",
    homepage = "https://gitea.com",
    authors = {"The Gitea Authors"},
    maintainers = {"go-gitea"},
    licenses = {"MIT"},
    repo = "https://github.com/go-gitea/gitea",
    docs = "https://docs.gitea.com/",

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"git", "server", "tools"},
    keywords = {"gitea", "git", "forge", "self-hosted", "service"},

    programs = {"gitea"},
    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/go-gitea/gitea/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/go-gitea/gitea/releases/download/${tag}/gitea-${version}-linux-amd64",
                        aarch64 = "https://github.com/go-gitea/gitea/releases/download/${tag}/gitea-${version}-linux-arm64",
                    },
                    windows = {
                        x86_64 = "https://github.com/go-gitea/gitea/releases/download/${tag}/gitea-${version}-windows-amd64.exe",
                    },
                } },
            },
        },
    },

    xpm = {
        linux = {
            deps = { runtime = {"xim:git"} },
            ["latest"] = { ref = "28.4.0" },
            ["28.4.0"] = {
                x86_64 = {
                    url = "https://github.com/go-gitea/gitea/releases/download/v28.4.0/gitea-28.4.0-linux-amd64",
                    sha256 = "154e775bd6bb589fc14cd93a689d8fbc64090aaa3ec537f0e3af298b13c6d386",
                },
                aarch64 = {
                    url = "https://github.com/go-gitea/gitea/releases/download/v28.4.0/gitea-28.4.0-linux-arm64",
                    sha256 = "5f8aad6a9fdb115170afc6691cb7dcb5f492dea82c5224385622cff093f66dbb",
                },
            },
        },
        windows = {
            deps = { runtime = {"xim:git"} },
            ["latest"] = { ref = "28.4.0" },
            ["28.4.0"] = {
                x86_64 = {
                    url = "https://github.com/go-gitea/gitea/releases/download/v28.4.0/gitea-28.4.0-windows-amd64.exe",
                    sha256 = "f67cfc9179dbcf43d730622df5006ee2fa64f626422c734cea89af50f7ad7cc3",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.libxpkg.fs")

local function binary_path()
    local name = os.getenv("OS") == "Windows_NT" and "gitea.exe" or "gitea"
    return pkginfo.install_dir() .. "/" .. name
end

local function shell_quote(value)
    return "'" .. tostring(value):gsub("'", "'\\''") .. "'"
end

function installed()
    return os.isfile(binary_path())
end

function install()
    local dir = pkginfo.install_dir()
    os.tryrm(dir)
    os.mkdir(dir)
    os.cp(pkginfo.install_file(), binary_path(), { force = true })

    if os.getenv("OS") ~= "Windows_NT" then
        fs.chmod(binary_path(), "0755")
    end
    return os.isfile(binary_path())
end

function config()
    xvm.add(package.name, { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove(package.name)
    return true
end
