package = {
    spec = "2",
    name = "hubble",
    description = "CLI for inspecting and filtering Cilium Hubble network flows",
    homepage = "https://github.com/cilium/hubble",
    repo = "https://github.com/cilium/hubble",
    docs = "https://docs.cilium.io/en/stable/observability/hubble/",
    authors = {"The Cilium Authors"},
    licenses = {"Apache-2.0"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "network", "kubernetes"},
    keywords = {"hubble", "cilium", "observability", "flows", "ebpf"},
    programs = {"hubble"},
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/cilium/hubble/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/cilium/hubble/releases/download/${tag}/hubble-linux-amd64.tar.gz",
                        aarch64 = "https://github.com/cilium/hubble/releases/download/${tag}/hubble-linux-arm64.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/cilium/hubble/releases/download/${tag}/hubble-darwin-amd64.tar.gz",
                        aarch64 = "https://github.com/cilium/hubble/releases/download/${tag}/hubble-darwin-arm64.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/cilium/hubble/releases/download/${tag}/hubble-windows-amd64.tar.gz",
                        aarch64 = "https://github.com/cilium/hubble/releases/download/${tag}/hubble-windows-arm64.tar.gz",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/cilium/hubble/releases/download/v${version}/hubble-linux-${arch_alias}.tar.gz",
            ["latest"] = { ref = "1.20.4" },
            ["1.20.4"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "78ed68bd56d244bf2691ae4ba186d78e87e6814df58573d6de6089d0e5d7ddd8",
                    aarch64 = "cccecf20e204c0bcbb2635c5efc9672fea0e33a58d01f04e94324caddb572250",
                },
            },
        },
        macosx = {
            source = "https://github.com/cilium/hubble/releases/download/v${version}/hubble-darwin-${arch_alias}.tar.gz",
            ["latest"] = { ref = "1.20.4" },
            ["1.20.4"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "c921ac12e36efaaa87c47c48a01c3532ff34520d6c04671971e59d491009b42b",
                    aarch64 = "f84c46cf861804b4269e5cc4b6aaf138c742c5bc09b06e49840fc99b58b72e25",
                },
            },
        },
        windows = {
            source = "https://github.com/cilium/hubble/releases/download/v${version}/hubble-windows-${arch_alias}.tar.gz",
            ["latest"] = { ref = "1.20.4" },
            ["1.20.4"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "edf1dd07944b472c83a428439c018901485d2f27c59587bda13da803dc4fa2af",
                    aarch64 = "14d64aded38e6ac1cb77580bb921cb5dd11a606bcaeb2d864a33e1a10cc29673",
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

function installed()
    assert(type(payload.present) == "function", "hubble requires the index payload module")
    return payload.present({ "hubble" }) or payload.present({ "hubble.exe" })
end

function install()
    assert(type(payload.require) == "function", "hubble requires the index payload module")
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local parent = archive:match("^(.*)/[^/]+$") or "."
    local windows = archive:find("hubble-windows-", 1, true) ~= nil
    local exe = windows and "hubble.exe" or "hubble"
    -- All six upstream tarballs contain only this executable, at the root.
    assert(os.isfile(parent .. "/" .. exe), "hubble: extracted executable missing from " .. parent)
    local dir = pkginfo.install_dir()
    os.tryrm(dir)
    fs.mkdir_p(dir)
    os.mv(parent .. "/" .. exe, dir .. "/" .. exe)
    if not windows then
        system.exec(string.format('chmod +x "%s"', dir .. "/" .. exe))
    end
    payload.require({ exe })
    return true
end

function config()
    xvm.add("hubble", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("hubble")
    return true
end
