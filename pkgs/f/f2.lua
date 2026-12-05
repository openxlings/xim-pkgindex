-- Official flat release archives include the executable, license, documentation,
-- and shell completion scripts. Windows upstream publishes x86_64 only.
package = {
    spec = "2",
    name = "f2",
    description = "A safe, cross-platform command-line batch file renamer",
    homepage = "https://f2.freshman.tech",
    authors = {"Ayooluwa Isaiah"},
    licenses = {"MIT"},
    repo = "https://github.com/ayoisaiah/f2",
    docs = "https://f2.freshman.tech/guide/",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "filesystem"},
    keywords = {"f2", "rename", "batch", "files"},
    programs = {"f2"},
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/ayoisaiah/f2/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/ayoisaiah/f2/releases/download/${tag}/f2_${version}_linux_amd64.tar.gz",
                        aarch64 = "https://github.com/ayoisaiah/f2/releases/download/${tag}/f2_${version}_linux_arm64.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/ayoisaiah/f2/releases/download/${tag}/f2_${version}_darwin_amd64.tar.gz",
                        aarch64 = "https://github.com/ayoisaiah/f2/releases/download/${tag}/f2_${version}_darwin_arm64.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/ayoisaiah/f2/releases/download/${tag}/f2_${version}_windows_amd64.zip",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/ayoisaiah/f2/releases/download/v${version}/f2_${version}_linux_${arch_alias}.tar.gz",
            ["latest"] = { ref = "2.2.2" },
            ["2.2.2"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "d44bca9d9a08721655e0fd4a3459f4c2b844abb896de3e6a74551e8bf5f51432",
                    aarch64 = "65a38d8fe73a386d86f5163235ba3df04fc6cd45f73a6f67bf90ea02f1b9abfd",
                },
            },
        },
        macosx = {
            source = "https://github.com/ayoisaiah/f2/releases/download/v${version}/f2_${version}_darwin_${arch_alias}.tar.gz",
            ["latest"] = { ref = "2.2.2" },
            ["2.2.2"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "2a037a55f25ee6c083af38ce3aafce885ecedfb13b17c867c2dc930320b5fae5",
                    aarch64 = "18d7cf76719b335b1b12ec7605b89637d6d832ec196beca9a0436e270252dd8c",
                },
            },
        },
        windows = {
            source = "https://github.com/ayoisaiah/f2/releases/download/v${version}/f2_${version}_windows_${arch_alias}.zip",
            ["latest"] = { ref = "2.2.2" },
            ["2.2.2"] = {
                arch_alias = { x86_64 = "amd64" },
                sha256 = {
                    x86_64 = "64eba7ddbadeca9cd5657b344058311f3c42d342c5e88f93a68d8f07fb8d0a53",
                },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.system")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")
import("xim.pkgindex.shell")

local function required_files()
    local archive = tostring(pkginfo.install_file() or "")
    local binary = archive:match("%.zip$") and "f2.exe" or "f2"
    return {
        binary, "LICENCE", "README.md", "CHANGELOG.md",
        "scripts/completions/f2.bash", "scripts/completions/f2.fish",
        "scripts/completions/f2.zsh",
    }
end

function installed()
    return payload.present(required_files())
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local files = required_files()
    if archive:match("%.zip$") then
        payload.unpack{}
    else
        local parent = archive:match("^(.*)/[^/]+$") or "."
        local dir = pkginfo.install_dir()
        if not os.isfile(parent .. "/f2") then
            error("f2: extracted binary is missing beside " .. archive)
        end
        os.tryrm(dir)
        fs.mkdir_p(dir .. "/scripts/completions")
        for _, name in ipairs(files) do
            os.mv(parent .. "/" .. name, dir .. "/" .. name)
        end
        system.exec("chmod +x " .. shell.quote(dir .. "/f2"))
    end
    return payload.require(files)
end

function config()
    xvm.add("f2", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("f2")
    return true
end
