-- Official CLI release cli-v0.19.0; hashes match its checksum manifest and assets.
-- Linux CGO/SQLite payloads need glibc (libc + libm), not a shared SQLite library.
-- Windows has no upstream arm64 asset; its imports are KERNEL32.dll and msvcrt.dll.
package = {
    spec = "2",
    name = "dnote",
    description = "A command-line notebook with offline notes, search and optional sync",
    homepage = "https://www.getdnote.com/",
    repo = "https://github.com/dnote/dnote",
    docs = "https://github.com/dnote/dnote#readme",
    authors = {"Dnote contributors"},
    licenses = {"Apache-2.0"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"cli", "productivity"},
    keywords = {"notes", "notebook", "sqlite", "offline"},
    programs = {"dnote"},
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/dnote/dnote/releases",
            tag = "cli-v${version}",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/dnote/dnote/releases/download/${tag}/dnote_${version}_linux_amd64.tar.gz",
                        aarch64 = "https://github.com/dnote/dnote/releases/download/${tag}/dnote_${version}_linux_arm64.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/dnote/dnote/releases/download/${tag}/dnote_${version}_darwin_amd64.tar.gz",
                        aarch64 = "https://github.com/dnote/dnote/releases/download/${tag}/dnote_${version}_darwin_arm64.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/dnote/dnote/releases/download/${tag}/dnote_${version}_windows_amd64.tar.gz",
                    },
                } },
            },
        },
    },
    xpm = {
        source = "https://github.com/dnote/dnote/releases/download/cli-v${version}/dnote_${version}_${os}_${arch_alias}.tar.gz",
        linux = {
            deps = {
                runtime = {"xim:glibc@>=2.39"},
                build = {"xim:patchelf"},
            },
            ["latest"] = { ref = "0.19.0" },
            ["0.19.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "aef90400de5152be3002955d5145a3d8a1e6dcacc105e7add07bd3c08241b861",
                    aarch64 = "208abe72b7e1e3b08a226c83ada1044ef08347a6def982f1e250814b2ea8a665",
                },
            },
        },
        macosx = {
            source = "https://github.com/dnote/dnote/releases/download/cli-v${version}/dnote_${version}_darwin_${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.19.0" },
            ["0.19.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "4e901312a94f99d019e0a33f8c650a3d083f5ac04cb103837781c27af9b839d8",
                    aarch64 = "294bcb426c4eebf23eacf9e202ba4f37ffc877b53287c35bbb024c22309a4a3c",
                },
            },
        },
        windows = {
            ["latest"] = { ref = "0.19.0" },
            ["0.19.0"] = {
                arch_alias = { x86_64 = "amd64" },
                sha256 = { x86_64 = "1ad651ff87972aeb87eb358cf5cddfcf51426308f473971a1f9ca0639b8d9a51" },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local function required_files()
    return {pkginfo.platform() == "windows" and "dnote.exe" or "dnote", "LICENSE", "README.md"}
end

function installed()
    return payload.present(required_files())
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local parent = archive:match("^(.*)/[^/]+$") or "."
    local dir = pkginfo.install_dir()
    -- These tarballs have no enclosing directory; the client extracts them here.
    fs.mkdir(dir)
    for _, file in ipairs(required_files()) do
        fs.move(parent .. "/" .. file, dir .. "/" .. file)
    end
    payload.require(required_files())
    return true
end

function config()
    xvm.add("dnote", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("dnote")
    return true
end
