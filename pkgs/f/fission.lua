-- CLI only: official standalone executables, not the Fission server manifests
-- or container images. Hashes agree with v1.27.0/checksums.txt and asset digests.
package = {
    spec = "2",
    name = "fission",
    description = "Command-line client for Fission serverless functions on Kubernetes",
    homepage = "https://fission.io/",
    authors = {"Fission contributors"},
    licenses = {"Apache-2.0"},
    repo = "https://github.com/fission/fission",
    docs = "https://fission.io/docs/",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"development", "cloud", "tools"},
    keywords = {"fission", "serverless", "kubernetes", "cli"},
    programs = {"fission"},
    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/fission/fission/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/fission/fission/releases/download/${tag}/fission-${tag}-linux-amd64",
                        aarch64 = "https://github.com/fission/fission/releases/download/${tag}/fission-${tag}-linux-arm64",
                    },
                    macosx = {
                        x86_64 = "https://github.com/fission/fission/releases/download/${tag}/fission-${tag}-darwin-amd64",
                        aarch64 = "https://github.com/fission/fission/releases/download/${tag}/fission-${tag}-darwin-arm64",
                    },
                    windows = {
                        x86_64 = "https://github.com/fission/fission/releases/download/${tag}/fission-${tag}-windows-amd64.exe",
                    },
                } },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/fission/fission/releases/download/v${version}/fission-v${version}-linux-${arch_alias}",
            ["latest"] = { ref = "1.27.0" },
            ["1.27.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "69eb82c53945ae8bdd5842933a88459b7004fe8eb2f0ab1c3de0a814e04ca9e9",
                    aarch64 = "13e2bde4bab4b447bb04ed202970338463005a9df0aa787075467b09d2a8b397",
                },
            },
        },
        macosx = {
            source = "https://github.com/fission/fission/releases/download/v${version}/fission-v${version}-darwin-${arch_alias}",
            ["latest"] = { ref = "1.27.0" },
            ["1.27.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "2e0b28f4a42b0c3c00257370a78a6a313115217eac83211e76e45c30bdb93e33",
                    aarch64 = "8d27fdfbe66d9ac2568cd4bd36f836b15951a082ad3c2e00e3c3a7379783e1cb",
                },
            },
        },
        windows = {
            source = "https://github.com/fission/fission/releases/download/v${version}/fission-v${version}-windows-${arch_alias}.exe",
            ["latest"] = { ref = "1.27.0" },
            ["1.27.0"] = {
                arch_alias = { x86_64 = "amd64" },
                sha256 = {
                    x86_64 = "4b06bffa713eaef73b169b79acb5f55092e068eb7c3253440ab8001ed9bef8a8",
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

local function executable()
    return os.getenv("OS") == "Windows_NT" and "fission.exe" or "fission"
end

function installed()
    return payload.present({executable()})
end

function install()
    local dir = pkginfo.install_dir()
    local target = dir .. "/" .. executable()
    fs.mkdir_p(dir)
    os.mv(pkginfo.install_file(), target)
    if executable() == "fission" then
        shell.exec({"chmod", "+x", target})
    end
    return payload.require({executable()})
end

function config()
    xvm.add("fission", {bindir = pkginfo.install_dir()})
    return true
end

function uninstall()
    xvm.remove("fission")
    return true
end
