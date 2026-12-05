-- Official raw binaries avoid archive-layout differences between platforms.
-- Hashes: kubernetes/kompose v1.39.0 SHA256_SUM (also GitHub asset digests).
-- Upstream publishes Windows amd64 only; no native Windows ARM64 asset exists.
package = {
    spec = "2",
    name = "kompose",
    description = "Convert Docker Compose applications into Kubernetes resources",
    homepage = "https://kompose.io",
    repo = "https://github.com/kubernetes/kompose",
    docs = "https://kompose.io/user-guide/",
    maintainers = {"kubernetes"},
    licenses = {"Apache-2.0"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "cli"},
    keywords = {"kubernetes", "docker", "compose", "conversion"},
    programs = {"kompose"},
    xvm_enable = true,
    extensions = {
        autoupdate = {
            source = "https://github.com/kubernetes/kompose/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/kubernetes/kompose/releases/download/${tag}/kompose-linux-amd64",
                            aarch64 = "https://github.com/kubernetes/kompose/releases/download/${tag}/kompose-linux-arm64",
                        },
                        macosx = {
                            x86_64 = "https://github.com/kubernetes/kompose/releases/download/${tag}/kompose-darwin-amd64",
                            aarch64 = "https://github.com/kubernetes/kompose/releases/download/${tag}/kompose-darwin-arm64",
                        },
                        windows = {
                            x86_64 = "https://github.com/kubernetes/kompose/releases/download/${tag}/kompose-windows-amd64.exe",
                        },
                    },
                },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/kubernetes/kompose/releases/download/v${version}/kompose-linux-${arch_alias}",
            ["latest"] = { ref = "1.39.0" },
            ["1.39.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "9a233e1e654f9cfb9ab179acc7d8b3082d509f3a3d3f587e46b095c1d183e538",
                    aarch64 = "388895871db14da25c9a4e790db94c398a31410bd8162d04acff185be144bd79",
                },
            },
        },
        macosx = {
            source = "https://github.com/kubernetes/kompose/releases/download/v${version}/kompose-darwin-${arch_alias}",
            ["latest"] = { ref = "1.39.0" },
            ["1.39.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "598c64dad4cb4aed04e530064daac3379bf44d7979e8d84ff591abcc04879d36",
                    aarch64 = "bdbb2e97ef23e4cf835dfe7278f5c61e5201b4bcfbfba51620e765cd23edb4d7",
                },
            },
        },
        windows = {
            source = "https://github.com/kubernetes/kompose/releases/download/v${version}/kompose-windows-amd64.exe",
            ["latest"] = { ref = "1.39.0" },
            ["1.39.0"] = {
                sha256 = {
                    x86_64 = "663ae6648256b0f58120ed5a2b810c6739a2b068e68d813b2a7fbc82341a7730",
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
    return payload.present({"kompose"}) or payload.present({"kompose.exe"})
end

function install()
    local windows = tostring(pkginfo.install_file()):lower():match("%.exe$") ~= nil
    local exe = windows and "kompose.exe" or "kompose"
    local dir = pkginfo.install_dir()
    os.tryrm(dir)
    fs.mkdir_p(dir)
    os.mv(pkginfo.install_file(), dir .. "/" .. exe)
    if not windows then
        shell.exec({"chmod", "+x", dir .. "/" .. exe})
    end
    payload.require({exe})
    return true
end

function config()
    xvm.add("kompose", {bindir = pkginfo.install_dir()})
    return true
end

function uninstall()
    xvm.remove("kompose")
    return true
end
