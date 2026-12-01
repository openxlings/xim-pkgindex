-- Vela CLI only: official archives wrap LICENSE, README.md and vela[.exe]
-- in <os>-<arch>/. The separate kubectl-vela plugin is not installed.
package = {
    spec = "2",
    name = "kubevela",
    description = "Vela CLI for the KubeVela application delivery platform",
    homepage = "https://kubevela.io/",
    repo = "https://github.com/kubevela/kubevela",
    docs = "https://kubevela.io/docs/cli/vela/",
    licenses = {"Apache-2.0"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"kubernetes", "tools"},
    keywords = {"kubevela", "vela", "oam", "kubernetes"},
    programs = {"vela"},
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/kubevela/kubevela/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/kubevela/kubevela/releases/download/${tag}/vela-${tag}-linux-amd64.tar.gz",
                        aarch64 = "https://github.com/kubevela/kubevela/releases/download/${tag}/vela-${tag}-linux-arm64.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/kubevela/kubevela/releases/download/${tag}/vela-${tag}-darwin-amd64.tar.gz",
                        aarch64 = "https://github.com/kubevela/kubevela/releases/download/${tag}/vela-${tag}-darwin-arm64.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/kubevela/kubevela/releases/download/${tag}/vela-${tag}-windows-amd64.zip",
                        aarch64 = "https://github.com/kubevela/kubevela/releases/download/${tag}/vela-${tag}-windows-arm64.zip",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/kubevela/kubevela/releases/download/v${version}/vela-v${version}-linux-${arch_alias}.tar.gz",
            ["latest"] = { ref = "1.11.2" },
            ["1.11.2"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "ebe703c1638b8858e766ad233b673f5c7be5897102451ea480f62de89bf3006b",
                    aarch64 = "e8b402a48e930d57d2e764e6b97948fb53949c1fab448d47f9285a6d4dd6866f",
                },
            },
        },
        macosx = {
            source = "https://github.com/kubevela/kubevela/releases/download/v${version}/vela-v${version}-darwin-${arch_alias}.tar.gz",
            ["latest"] = { ref = "1.11.2" },
            ["1.11.2"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "d977b4efe6fa59797f58ced70b7a2b810b5a06ca50caaddf8169402c89a93b36",
                    aarch64 = "41326472147c44189d0e2af15ce20e02950d40fc25e654c854643d43b6332620",
                },
            },
        },
        windows = {
            source = "https://github.com/kubevela/kubevela/releases/download/v${version}/vela-v${version}-windows-${arch_alias}.zip",
            ["latest"] = { ref = "1.11.2" },
            ["1.11.2"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "ee08fdb23df1da68bf663e65ed264e6a722aa3f1512b0803c0b4e2e28ee19274",
                    aarch64 = "b440cfb03e4cb693e3e5c5131347f513e0b3379a9cae0d56d4c3a4dd4ec22f73",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

function installed()
    return payload.present({ "vela", "LICENSE", "README.md" })
        or payload.present({ "vela.exe", "LICENSE", "README.md" })
end

function install()
    local windows = tostring(pkginfo.install_file()):match("%.zip$") ~= nil
    payload.unpack({
        extracted = {
            "linux-amd64", "linux-arm64", "darwin-amd64", "darwin-arm64",
            "windows-amd64", "windows-arm64",
        },
        strip = 1,
    })
    payload.require({ windows and "vela.exe" or "vela", "LICENSE", "README.md" })
    return true
end

function config()
    xvm.add("vela", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("vela")
    return true
end
