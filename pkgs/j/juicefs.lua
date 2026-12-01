-- Official v1.4.2 archives are flat: juicefs[.exe], LICENSE and both READMEs.
-- All five resources match the upstream release's checksums.txt.
-- Both Linux ELFs are static (no PT_INTERP or DT_NEEDED); macOS and Windows
-- import only system libraries. FUSE/WinFsp is optional for mounting, not for
-- offline format/status/dump/load/sync; this package never installs a driver.
package = {
    spec = "2",
    name = "juicefs",
    description = "Distributed file system client with object storage and pluggable metadata engines",
    homepage = "https://juicefs.com/",
    authors = {"Juicedata"},
    licenses = {"Apache-2.0"},
    repo = "https://github.com/juicedata/juicefs",
    docs = "https://juicefs.com/docs/community/",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "storage"},
    keywords = {"juicefs", "filesystem", "object-storage", "sqlite", "sync"},
    programs = {"juicefs"},
    xvm_enable = true,
    ci = { mirror = true },

    -- No CN mirror has been verified. Windows ARM64 is not released upstream.
    extensions = {
        autoupdate = {
            source = "https://github.com/juicedata/juicefs/releases",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            x86_64 = "https://github.com/juicedata/juicefs/releases/download/${tag}/juicefs-${version}-linux-amd64.tar.gz",
                            aarch64 = "https://github.com/juicedata/juicefs/releases/download/${tag}/juicefs-${version}-linux-arm64.tar.gz",
                        },
                        macosx = {
                            x86_64 = "https://github.com/juicedata/juicefs/releases/download/${tag}/juicefs-${version}-darwin-amd64.tar.gz",
                            aarch64 = "https://github.com/juicedata/juicefs/releases/download/${tag}/juicefs-${version}-darwin-arm64.tar.gz",
                        },
                        windows = {
                            x86_64 = "https://github.com/juicedata/juicefs/releases/download/${tag}/juicefs-${version}-windows-amd64.zip",
                        },
                    },
                },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/juicedata/juicefs/releases/download/v${version}/juicefs-${version}-linux-${arch_alias}.tar.gz",
            ["latest"] = { ref = "1.4.2" },
            ["1.4.2"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "79648a0a67145bf42ca4e8336578c13a5bbc9a0bd34df340b3b93dac1e975247",
                    aarch64 = "19f72a30d3642a2f7971c8c4a31d2647de62f19520716e85c3a777de5f4c9036",
                },
            },
        },
        macosx = {
            source = "https://github.com/juicedata/juicefs/releases/download/v${version}/juicefs-${version}-darwin-${arch_alias}.tar.gz",
            ["latest"] = { ref = "1.4.2" },
            ["1.4.2"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "ebbd140dc1870653317129ccd08c401fa4c898f15dc962a66e94a77ea0a7d8c5",
                    aarch64 = "36167e3bb12657bd886f9ab5509b2b0800897da5cf84069b0970031ce53456cc",
                },
            },
        },
        windows = {
            source = "https://github.com/juicedata/juicefs/releases/download/v${version}/juicefs-${version}-windows-${arch_alias}.zip",
            ["latest"] = { ref = "1.4.2" },
            ["1.4.2"] = {
                arch_alias = { x86_64 = "amd64" },
                sha256 = {
                    x86_64 = "a45991661c0775f3961740f1d3ad6524e885e2492043cc09f96b9fab71db78b7",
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
import("xim.pkgindex.winpath")

local function required_files(exe)
    return { exe, "LICENSE", "README.md", "README_CN.md" }
end

function installed()
    return payload.present(required_files("juicefs"))
        or payload.present(required_files("juicefs.exe"))
end

function install()
    local archive = tostring(pkginfo.install_file() or "")
    if archive == "" or not os.isfile(archive) then
        error("juicefs: archive not found: " .. archive)
    end
    local dir = pkginfo.install_dir()
    local is_win = archive:find("-windows-", 1, true) ~= nil
    os.tryrm(dir)
    fs.mkdir_p(dir)
    if is_win then
        local tar = winpath.native((os.getenv("SystemRoot") or "C:/Windows") .. "/System32/tar.exe")
        system.exec(string.format('"%s" -xf "%s" -C "%s"',
            tar, winpath.native(archive), winpath.native(dir)))
    else
        system.exec(string.format('tar -xzf "%s" -C "%s"', archive, dir))
        if os.isfile(dir .. "/juicefs") then
            system.exec(string.format('chmod +x "%s/juicefs"', dir))
        end
    end
    payload.require(required_files(is_win and "juicefs.exe" or "juicefs"))
    return true
end

function config()
    xvm.add("juicefs", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    -- Deregister the client only; never touch metadata, buckets or user caches.
    xvm.remove("juicefs")
    return true
end
