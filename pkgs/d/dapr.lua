-- Dapr sidecar runtime only: daprd, not the bootstrap CLI from dapr/cli.
-- Does not install Docker/Kubernetes, run dapr init, or start a service.
-- Official standard-component archives contain one flat daprd/daprd.exe.
package = {
    spec = "2",
    name = "dapr",
    description = "Dapr daprd sidecar runtime (not the dapr bootstrap CLI); no Docker/Kubernetes setup or service startup",
    homepage = "https://dapr.io",
    repo = "https://github.com/dapr/dapr",
    docs = "https://docs.dapr.io/reference/arguments-annotations-overview/daprd-arguments/",
    maintainers = {"dapr"},
    licenses = {"Apache-2.0"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"runtime", "distributed", "tools"},
    keywords = {"dapr", "daprd", "sidecar", "microservices"},
    programs = {"daprd"},
    xvm_enable = true,

    -- Only upstream resources: no unverified CN mirror or stablecomponents flavor.
    extensions = {
        autoupdate = {
            source = "https://github.com/dapr/dapr/releases",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            x86_64 = "https://github.com/dapr/dapr/releases/download/${tag}/daprd_linux_amd64.tar.gz",
                            aarch64 = "https://github.com/dapr/dapr/releases/download/${tag}/daprd_linux_arm64.tar.gz",
                        },
                        macosx = {
                            x86_64 = "https://github.com/dapr/dapr/releases/download/${tag}/daprd_darwin_amd64.tar.gz",
                            aarch64 = "https://github.com/dapr/dapr/releases/download/${tag}/daprd_darwin_arm64.tar.gz",
                        },
                        windows = {
                            x86_64 = "https://github.com/dapr/dapr/releases/download/${tag}/daprd_windows_amd64.zip",
                        },
                    },
                },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/dapr/dapr/releases/download/v${version}/daprd_linux_${arch_alias}.tar.gz",
            ["latest"] = { ref = "1.19.2" },
            ["1.19.2"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "a5ab822a607f158666c214b918785698883202278312d931da63a6c24d61c8e4",
                    aarch64 = "6db856c7c9af7e266e39b2a941ad95951d141b65648c76ce7dd7d16545fa6847",
                },
            },
        },
        macosx = {
            source = "https://github.com/dapr/dapr/releases/download/v${version}/daprd_darwin_${arch_alias}.tar.gz",
            ["latest"] = { ref = "1.19.2" },
            ["1.19.2"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "2a2b2d15d3b0fadf4e22bcce96ea3dafafd46805c2cb686c3df5bb49dc59b336",
                    aarch64 = "f66f07cddf7610b528e06dbe5f9bf6aae04e42cb37399257ff9ab2982df34c38",
                },
            },
        },
        windows = {
            source = "https://github.com/dapr/dapr/releases/download/v${version}/daprd_windows_amd64.zip",
            ["latest"] = { ref = "1.19.2" },
            ["1.19.2"] = {
                sha256 = {
                    x86_64 = "6ba157c963eb9fce08360fc4b6e7eb670691a417efb029de8b80e553eeb16211",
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
    return payload.present({ "daprd" }) or payload.present({ "daprd.exe" })
end

function install()
    local archive = tostring(pkginfo.install_file())
    local dir = pkginfo.install_dir()
    local windows = archive:lower():match("%.zip$") ~= nil
    local exe = windows and "daprd.exe" or "daprd"
    if windows then
        payload.unpack{}
    else
        os.tryrm(dir)
        fs.mkdir_p(dir)
        shell.exec({ "tar", "-xzf", archive, "-C", dir })
        shell.exec({ "chmod", "+x", dir .. "/" .. exe })
    end
    payload.require({ exe })
    return true
end

function config()
    xvm.add("dapr", { type = "group" })
    xvm.add("daprd", { bindir = pkginfo.install_dir(), binding = "dapr@" .. pkginfo.version() })
    return true
end

function uninstall()
    xvm.remove("daprd")
    xvm.remove("dapr")
    return true
end
