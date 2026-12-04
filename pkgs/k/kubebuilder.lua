-- Official v4.16.0 single-file binaries; Linux builds are CGO-disabled/static.
-- Upstream publishes Linux and macOS, but no native Windows binary.
-- The standalone CLI needs no Go toolchain for version/help/completion.
-- Project scaffolding/build/test/deploy operations additionally need Go, make,
-- and (depending on the operation) Docker, kubectl, and a Kubernetes cluster;
-- these user-selected development tools are not installation dependencies.
package = {
    spec = "2",
    name = "kubebuilder",
    description = "SDK and CLI for building Kubernetes APIs and controllers with Go",
    homepage = "https://kubebuilder.io",
    repo = "https://github.com/kubernetes-sigs/kubebuilder",
    docs = "https://book.kubebuilder.io",
    maintainers = {"Kubernetes SIG API Machinery"},
    licenses = {"Apache-2.0"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"kubernetes", "development", "cli"},
    keywords = {"kubebuilder", "kubernetes", "operator", "controller", "scaffold"},
    programs = {"kubebuilder"},
    xvm_enable = true,

    -- Official upstream only: no CN mirror has been verified.
    extensions = {
        autoupdate = {
            source = "https://github.com/kubernetes-sigs/kubebuilder/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/kubernetes-sigs/kubebuilder/releases/download/${tag}/kubebuilder_linux_amd64",
                            aarch64 = "https://github.com/kubernetes-sigs/kubebuilder/releases/download/${tag}/kubebuilder_linux_arm64",
                        },
                        macosx = {
                            x86_64 = "https://github.com/kubernetes-sigs/kubebuilder/releases/download/${tag}/kubebuilder_darwin_amd64",
                            aarch64 = "https://github.com/kubernetes-sigs/kubebuilder/releases/download/${tag}/kubebuilder_darwin_arm64",
                        },
                    },
                },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/kubernetes-sigs/kubebuilder/releases/download/v${version}/kubebuilder_linux_${arch_alias}",
            ["latest"] = { ref = "4.16.0" },
            ["4.16.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "539984e58832044f2326b1bb940c1eaf784f1849e65d06d3a4a4a8b5dfac7ca7",
                    aarch64 = "6833432c8faab62d2ca6b583f32c88b0a3d1b7264562739c202084c996a55845",
                },
            },
        },
        macosx = {
            source = "https://github.com/kubernetes-sigs/kubebuilder/releases/download/v${version}/kubebuilder_darwin_${arch_alias}",
            ["latest"] = { ref = "4.16.0" },
            ["4.16.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "110d913c131d8eb41000b573d73e62c75777bbddeaea61626ed06d7fecad7ac7",
                    aarch64 = "69f5e207cf35193c78546b0e6dccfc42c44b24ceba81d3e22bab453ae118c328",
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
    return payload.present({ "kubebuilder" })
end

function install()
    local dir = pkginfo.install_dir()
    os.tryrm(dir)
    fs.mkdir_p(dir)
    os.mv(pkginfo.install_file(), dir .. "/kubebuilder")
    shell.exec({ "chmod", "+x", dir .. "/kubebuilder" })
    payload.require({ "kubebuilder" })
    return true
end

function config()
    xvm.add("kubebuilder", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("kubebuilder")
    return true
end
