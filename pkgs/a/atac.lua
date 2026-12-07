-- Official v0.24.0 release-asset SHA256 digests, verified against downloaded archives.
package = {
    spec = "2",
    name = "atac",
    description = "Account-free terminal API client with collections and a full command-line interface",
    homepage = "https://atac.julien-cpsn.com",
    authors = {"julien-cpsn"},
    licenses = {"MIT"},
    repo = "https://github.com/Julien-cpsn/ATAC",
    docs = "https://atac.julien-cpsn.com",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"developer-tools", "cli", "network"},
    keywords = {"atac", "api", "http", "postman", "collections", "tui"},
    programs = {"atac"},
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/Julien-cpsn/ATAC/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/Julien-cpsn/ATAC/releases/download/${tag}/atac-${tag}-x86_64-unknown-linux-musl.tar.gz",
                        aarch64 = "https://github.com/Julien-cpsn/ATAC/releases/download/${tag}/atac-${tag}-aarch64-unknown-linux-musl.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/Julien-cpsn/ATAC/releases/download/${tag}/atac-${tag}-x86_64-apple-darwin.tar.gz",
                        aarch64 = "https://github.com/Julien-cpsn/ATAC/releases/download/${tag}/atac-${tag}-aarch64-apple-darwin.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/Julien-cpsn/ATAC/releases/download/${tag}/atac-${tag}-x86_64-pc-windows-msvc.zip",
                        aarch64 = "https://github.com/Julien-cpsn/ATAC/releases/download/${tag}/atac-${tag}-aarch64-pc-windows-msvc.zip",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/Julien-cpsn/ATAC/releases/download/v${version}/atac-v${version}-${arch}-unknown-linux-musl.tar.gz",
            ["latest"] = { ref = "0.24.0" },
            ["0.24.0"] = { sha256 = {
                x86_64 = "cc9561783c82b317c1e2781c164fd46b65cd65db610cc2e67b39ab63d76014d1",
                aarch64 = "b18b23addd2e2bd57a634fe50aac63c9ff324e2cfa39f0fd6bb7fdc27f53b8e7",
            } },
        },
        macosx = {
            source = "https://github.com/Julien-cpsn/ATAC/releases/download/v${version}/atac-v${version}-${arch}-apple-darwin.tar.gz",
            ["latest"] = { ref = "0.24.0" },
            ["0.24.0"] = { sha256 = {
                x86_64 = "33a6d9e2cd3201700c25dc289bbb5a1b64752b1860d9acce719d024efb81d8e6",
                aarch64 = "1e7eca299b166215cf8aac346384e8be22694acb37c4384b5bda9d04afea7334",
            } },
        },
        windows = {
            source = "https://github.com/Julien-cpsn/ATAC/releases/download/v${version}/atac-v${version}-${arch}-pc-windows-msvc.zip",
            ["latest"] = { ref = "0.24.0" },
            ["0.24.0"] = { sha256 = {
                x86_64 = "927b165091e5aaf4ed58849fe7af9eae310f7bab61c641800c2405a0a835f4e5",
                aarch64 = "d3ef3a7391d95e6a9020ebcf1ae3f2a8147c5d02b51e90db1638df6e10025968",
            } },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.system")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local function required_files()
    return {pkginfo.platform() == "windows" and "atac.exe" or "atac"}
end

function installed()
    if payload.present(required_files()) then return pkginfo.version() end
    return false
end

function install()
    local archive = tostring(pkginfo.install_file())
    local dir = pkginfo.install_dir()
    local parent = archive:gsub("\\", "/"):match("^(.*)/[^/]+$") or "."
    local exe = required_files()[1]
    os.tryrm(dir)
    if os.isfile(parent .. "/" .. exe) then
        fs.mkdir_p(dir)
        os.mv(parent .. "/" .. exe, dir .. "/" .. exe)
    elseif pkginfo.platform() == "windows" then
        -- Flat upstream zip; use the shared Windows system-tar extraction.
        payload.unpack{}
    else
        -- The tarballs contain one executable at the archive root.
        fs.mkdir_p(dir)
        system.exec(string.format('tar -xzf "%s" -C "%s"', archive, dir))
    end
    payload.require(required_files())
    return true
end

function config()
    xvm.add(package.name, { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove(package.name)
    return true
end
