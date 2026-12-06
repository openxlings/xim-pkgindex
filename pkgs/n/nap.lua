-- Official v0.1.1 archives are flat (nap + README.md). Linux binaries are
-- statically linked Go executables; upstream publishes no Windows release.
package = {
    spec = "2",
    name = "nap",
    description = "Terminal code snippet manager with a command-line and text user interface",
    homepage = "https://github.com/maaslalani/nap",
    repo = "https://github.com/maaslalani/nap",
    docs = "https://github.com/maaslalani/nap#readme",
    authors = { "Maas Lalani" },
    licenses = { "MIT" },
    type = "package",
    archs = { "x86_64", "aarch64" },
    status = "stable",
    categories = { "tools", "cli" },
    keywords = { "snippet", "code", "tui" },
    programs = { "nap" },
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/maaslalani/nap/releases",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            x86_64 = "https://github.com/maaslalani/nap/releases/download/${tag}/nap_${version}_linux_amd64.tar.gz",
                            aarch64 = "https://github.com/maaslalani/nap/releases/download/${tag}/nap_${version}_linux_arm64.tar.gz",
                        },
                        macosx = {
                            x86_64 = "https://github.com/maaslalani/nap/releases/download/${tag}/nap_${version}_darwin_amd64.tar.gz",
                            aarch64 = "https://github.com/maaslalani/nap/releases/download/${tag}/nap_${version}_darwin_arm64.tar.gz",
                        },
                    },
                },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/maaslalani/nap/releases/download/v${version}/nap_${version}_linux_${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.1.1" },
            ["0.1.1"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "6d9ded2bfadee19a41a085c8f6cb5890efe9feaa52d0c58cba5e85635360f781",
                    aarch64 = "da7e73bcf6c898923c98d3a8b400ef1fbb17ebfe856dbab2f331eb2bfbed7ba7",
                },
            },
        },
        macosx = {
            source = "https://github.com/maaslalani/nap/releases/download/v${version}/nap_${version}_darwin_${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.1.1" },
            ["0.1.1"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "e2b371b4e486c8692c46da74631ddfddc3f58b50c8c93759432730ace5728ff6",
                    aarch64 = "052575114be1b4aef4a9b2e4d58b95c0d2d0e4c8923bfdd39fdb76a3f1891dcf",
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

function installed()
    if payload.present({ "nap", "README.md" }) then
        return pkginfo.version()
    end
end

function install()
    local dir = pkginfo.install_dir()
    os.tryrm(dir)
    fs.mkdir_p(dir)
    shell.exec({ "tar", "-xzf", pkginfo.install_file(), "-C", dir })
    shell.exec({ "chmod", "+x", dir .. "/nap" })
    return payload.require({ "nap", "README.md" })
end

function config()
    xvm.add("nap", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("nap")
    return true
end
