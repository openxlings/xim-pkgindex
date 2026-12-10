-- Official 4.19.1 archives are flat: cloudreve[.exe], LICENSE and both READMEs.
-- SHA256 values were checked against upstream checksums.txt and all six downloads.
-- The frontend is embedded in the executable. Installation never starts the server,
-- initializes a database/admin account, or writes a user configuration.
package = {
    spec = "2",
    name = "cloudreve",
    description = "Self-hosted file management and sharing with multiple storage providers",
    homepage = "https://cloudreve.org",
    repo = "https://github.com/cloudreve/cloudreve",
    docs = "https://docs.cloudreve.org",
    licenses = {"GPL-3.0"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"network", "storage"},
    keywords = {"cloudreve", "cloud", "storage", "file-sharing"},
    programs = {"cloudreve"},
    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/cloudreve/cloudreve/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/cloudreve/cloudreve/releases/download/${tag}/cloudreve_${version}_linux_amd64.tar.gz",
                        aarch64 = "https://github.com/cloudreve/cloudreve/releases/download/${tag}/cloudreve_${version}_linux_arm64.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/cloudreve/cloudreve/releases/download/${tag}/cloudreve_${version}_darwin_amd64.tar.gz",
                        aarch64 = "https://github.com/cloudreve/cloudreve/releases/download/${tag}/cloudreve_${version}_darwin_arm64.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/cloudreve/cloudreve/releases/download/${tag}/cloudreve_${version}_windows_amd64.zip",
                        aarch64 = "https://github.com/cloudreve/cloudreve/releases/download/${tag}/cloudreve_${version}_windows_arm64.zip",
                    },
                } },
            },
        },
    },

    xpm = {
        linux = {
            source = {
                -- CN = the same bytes at gitcode.com/xlings-res/cloudreve
                GLOBAL = "https://github.com/cloudreve/cloudreve/releases/download/${version}/cloudreve_${version}_linux_${arch_alias}.tar.gz",
                CN = "https://gitcode.com/xlings-res/cloudreve/releases/download/${version}/cloudreve_${version}_linux_${arch_alias}.tar.gz",
            },
            ["latest"] = { ref = "4.19.1" },
            ["4.19.1"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "287a1f59adb1249af15cd550b191d2fa71132bfd125fead8578f20152c4b99de",
                    aarch64 = "f55d77e0e5eb8bc699a9a6bb1216b0ee3afa3bfe8d7c9d405ca9845339ae7b0e",
                },
                revision = 1,
            },
        },
        macosx = {
            source = {
                -- CN = the same bytes at gitcode.com/xlings-res/cloudreve
                GLOBAL = "https://github.com/cloudreve/cloudreve/releases/download/${version}/cloudreve_${version}_darwin_${arch_alias}.tar.gz",
                CN = "https://gitcode.com/xlings-res/cloudreve/releases/download/${version}/cloudreve_${version}_darwin_${arch_alias}.tar.gz",
            },
            ["latest"] = { ref = "4.19.1" },
            ["4.19.1"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "f4dd69731ca52e39399a54dada5a8ec8a6bcb939ae70a70441f11882a6e270a0",
                    aarch64 = "a67577da69a77fd11246fc663604b6edabf3392149db764243bfcf496f581620",
                },
                revision = 1,
            },
        },
        windows = {
            source = {
                -- CN = the same bytes at gitcode.com/xlings-res/cloudreve
                GLOBAL = "https://github.com/cloudreve/cloudreve/releases/download/${version}/cloudreve_${version}_windows_${arch_alias}.zip",
                CN = "https://gitcode.com/xlings-res/cloudreve/releases/download/${version}/cloudreve_${version}_windows_${arch_alias}.zip",
            },
            ["latest"] = { ref = "4.19.1" },
            ["4.19.1"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "bdfdfcff0dca6dcfd800ddc817b505c64abf7d069de67e366cb6d4d0b3f8d6ab",
                    aarch64 = "9e3509611882bd8c01fc07eac13d32230c23e03c00c5c82e41d3f35012929538",
                },
                revision = 1,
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
    local windows = tostring(pkginfo.install_file()):lower():match("%.zip$")
        or os.getenv("OS") == "Windows_NT"
    return { windows and "cloudreve.exe" or "cloudreve", "LICENSE", "README.md", "README_zh-CN.md" }
end

function installed()
    return payload.present(required_files())
end

function install()
    local files = required_files()
    if files[1] == "cloudreve.exe" then
        payload.unpack{}
    else
        -- Extract the flat tarball directly, never move the shared download tree.
        local dir = pkginfo.install_dir()
        os.tryrm(dir)
        fs.mkdir_p(dir)
        shell.exec({"tar", "-xzf", pkginfo.install_file(), "-C", dir})
        shell.exec({"chmod", "+x", dir .. "/cloudreve"})
    end
    return payload.require(files)
end

function config()
    xvm.add("cloudreve", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("cloudreve")
    return true
end
