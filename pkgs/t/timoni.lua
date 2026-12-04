-- Upstream v0.38.0 archives are flat: LICENSE and timoni[.exe].
-- All six archives match timoni_0.38.0_checksums.txt; Linux binaries are static Go.
package = {
    spec = "2",
    name = "timoni",
    description = "Kubernetes package manager powered by CUE and OCI",
    homepage = "https://timoni.sh",
    repo = "https://github.com/stefanprodan/timoni",
    docs = "https://timoni.sh/docs/",
    authors = {"Stefan Prodan"},
    maintainers = {"https://github.com/stefanprodan/timoni/graphs/contributors"},
    licenses = {"Apache-2.0"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"kubernetes", "tools"},
    keywords = {"kubernetes", "cue", "oci", "gitops"},
    programs = {"timoni"},
    xvm_enable = true,
    ci = { mirror = true },

    extensions = {
        autoupdate = {
            source = "https://github.com/stefanprodan/timoni/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/stefanprodan/timoni/releases/download/${tag}/timoni_${version}_linux_amd64.tar.gz",
                        aarch64 = "https://github.com/stefanprodan/timoni/releases/download/${tag}/timoni_${version}_linux_arm64.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/stefanprodan/timoni/releases/download/${tag}/timoni_${version}_darwin_amd64.tar.gz",
                        aarch64 = "https://github.com/stefanprodan/timoni/releases/download/${tag}/timoni_${version}_darwin_arm64.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/stefanprodan/timoni/releases/download/${tag}/timoni_${version}_windows_amd64.zip",
                        aarch64 = "https://github.com/stefanprodan/timoni/releases/download/${tag}/timoni_${version}_windows_arm64.zip",
                    },
                } },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/stefanprodan/timoni/releases/download/v${version}/timoni_${version}_linux_${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.38.0" },
            ["0.38.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "ca7a2f5e5a322dce76a1e33220584d61195e987af90eea47f26a5635dc5a3c41",
                    aarch64 = "1ce88483b7325040e594458e5e717a17481725cfc2f176be8013d2289026c829",
                },
            },
        },
        macosx = {
            source = "https://github.com/stefanprodan/timoni/releases/download/v${version}/timoni_${version}_darwin_${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.38.0" },
            ["0.38.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "36b148e9c0e352e9eb4f82ecac66ea3b72cce8382df1ae1e8eda534ee3870f29",
                    aarch64 = "a0ed75848defbdfbb24f35a06ef654e63549073aa969295a2294feb31f886691",
                },
            },
        },
        windows = {
            source = "https://github.com/stefanprodan/timoni/releases/download/v${version}/timoni_${version}_windows_${arch_alias}.zip",
            ["latest"] = { ref = "0.38.0" },
            ["0.38.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "e664cfc7c7507a71605d5932c8a249a3151d035e416ec85ce6778387cd995ff4",
                    aarch64 = "14ecfe0ddaefc2b2ef97855b5b05f77e553e62b0d280f76cf18d8677780f6af0",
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
    return { exe, "LICENSE" }
end

function installed()
    return payload.present(required_files("timoni"))
        or payload.present(required_files("timoni.exe"))
end

function install()
    local archive = pkginfo.install_file()
    local windows = archive:match("%.zip$") ~= nil
    local dir = pkginfo.install_dir()
    if windows then
        payload.unpack{}
    else
        os.tryrm(dir)
        fs.mkdir_p(dir)
        shell.exec({ "tar", "-xzf", archive, "-C", dir })
        shell.exec({ "chmod", "+x", dir .. "/timoni" })
    end
    payload.require(required_files(windows and "timoni.exe" or "timoni"))
    return true
end

function config()
    xvm.add("timoni", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("timoni")
    return true
end
