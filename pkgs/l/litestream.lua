-- Official flat archives are preserved inside the versioned package root.
-- The bundled etc/ files are examples only: no system config or service setup.
package = {
    spec = "2",
    name = "litestream",
    description = "Streaming replication and point-in-time recovery for SQLite databases",
    homepage = "https://litestream.io/",
    authors = {"Ben Johnson"},
    maintainers = {"benbjohnson"},
    licenses = {"Apache-2.0"},
    repo = "https://github.com/benbjohnson/litestream",
    docs = "https://litestream.io/reference/",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"database", "backup", "tools"},
    keywords = {"litestream", "sqlite", "replication", "backup", "recovery"},
    programs = {"litestream"},
    xvm_enable = true,
    xpm = {
        linux = {
            source = "https://github.com/benbjohnson/litestream/releases/download/v${version}/litestream-${version}-linux-${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.5.18" },
            ["0.5.18"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "d3687b9fd0f2e9426bbd3da828429ff3f1dfc5c9b74d54fdf028e4ee510e7dea",
                    aarch64 = "922a09e6a7ac67f2095571894dc6382e94e1dd4cdd9674883ddf1a8e74ab982d",
                },
            },
        },
        macosx = {
            source = "https://github.com/benbjohnson/litestream/releases/download/v${version}/litestream-${version}-darwin-${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.5.18" },
            ["0.5.18"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "25846be4fc4a4e0b4fd9ac5d0e019c10ec70a4dc12fe84255f5607b8b9a520e0",
                    aarch64 = "6d3e0875e5416628ef3d274e8f7bb0ecc2a19cbbe76b9ba43efe9901d82a5c84",
                },
            },
        },
        windows = {
            source = "https://github.com/benbjohnson/litestream/releases/download/v${version}/litestream-${version}-windows-${arch_alias}.zip",
            ["latest"] = { ref = "0.5.18" },
            ["0.5.18"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "7cc9115cb3ff2ee4800d476a328ffca6e8f3504da15e010b8c9c8ef1b9ab811f",
                    aarch64 = "8b896d6c2143766d98e063b234dac7c7dae4e6ddaa6036a0ebe329270910a584",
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

local function required_files(exe)
    return { exe, "LICENSE", "README.md", "etc/litestream.service", "etc/litestream.yml" }
end

function installed()
    return payload.present(required_files("litestream"))
        or payload.present(required_files("litestream.exe"))
end

function install()
    local archive = tostring(pkginfo.install_file() or ""):gsub("\\", "/")
    local dir = pkginfo.install_dir()
    local is_win = archive:match("%.zip$") ~= nil
    if is_win then
        payload.unpack{}
    else
        if archive == "" or not os.isfile(archive) then
            error("litestream: archive not found: " .. archive)
        end
        os.tryrm(dir)
        fs.mkdir_p(dir)
        shell.exec({ "tar", "-xzf", archive, "-C", dir })
    end
    payload.require(required_files(is_win and "litestream.exe" or "litestream"))
    return true
end

function config()
    xvm.add("litestream", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("litestream")
    return true
end
