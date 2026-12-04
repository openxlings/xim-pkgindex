-- Official raw executables; SHA256 values match upstream checksums.txt and asset digests.
package = {
    spec = "2",
    name = "grpc-health-probe",
    description = "A command-line health checker for gRPC services",
    type = "package",
    licenses = { "Apache-2.0" },
    repo = "https://github.com/grpc-ecosystem/grpc-health-probe",
    homepage = "https://github.com/grpc-ecosystem/grpc-health-probe",
    archs = { "x86_64", "aarch64" },
    status = "stable",
    categories = { "development", "tools" },
    keywords = { "grpc", "health", "probe", "kubernetes" },
    programs = { "grpc_health_probe", "grpc-health-probe" },
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/grpc-ecosystem/grpc-health-probe/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/grpc-ecosystem/grpc-health-probe/releases/download/${tag}/grpc_health_probe-linux-amd64",
                        aarch64 = "https://github.com/grpc-ecosystem/grpc-health-probe/releases/download/${tag}/grpc_health_probe-linux-arm64",
                    },
                    macosx = {
                        x86_64 = "https://github.com/grpc-ecosystem/grpc-health-probe/releases/download/${tag}/grpc_health_probe-darwin-amd64",
                        aarch64 = "https://github.com/grpc-ecosystem/grpc-health-probe/releases/download/${tag}/grpc_health_probe-darwin-arm64",
                    },
                    windows = {
                        x86_64 = "https://github.com/grpc-ecosystem/grpc-health-probe/releases/download/${tag}/grpc_health_probe-windows-amd64.exe",
                        aarch64 = "https://github.com/grpc-ecosystem/grpc-health-probe/releases/download/${tag}/grpc_health_probe-windows-arm64.exe",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/grpc-ecosystem/grpc-health-probe/releases/download/v${version}/grpc_health_probe-linux-${arch_alias}",
            ["latest"] = { ref = "0.4.63" },
            ["0.4.63"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "d5edc8957224e986350751dee39ea408d9333a31337bce2e4f1678f41d950fe6",
                    aarch64 = "5f7a2b6fecc33fedbfde1b37eff0420ae9163fdac55cce79f1e363ff79c22af3",
                },
            },
        },
        macosx = {
            source = "https://github.com/grpc-ecosystem/grpc-health-probe/releases/download/v${version}/grpc_health_probe-darwin-${arch_alias}",
            ["latest"] = { ref = "0.4.63" },
            ["0.4.63"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "cf6455be52593c7171c64e55e7b6355e2815b771fed73ed36011faf2fbf64834",
                    aarch64 = "95b145830d2b4040c953dcf0c78772389d8b49ef7b7c5a1f74b130d051b3d1b5",
                },
            },
        },
        windows = {
            source = "https://github.com/grpc-ecosystem/grpc-health-probe/releases/download/v${version}/grpc_health_probe-windows-${arch_alias}.exe",
            ["latest"] = { ref = "0.4.63" },
            ["0.4.63"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "1871763617d778c6122d5a35cbc56c4accc5e5b0ebe3445235610b5c48227171",
                    aarch64 = "912f3757b09839013460492ec0e46eb46d55d02efa3f45957e56feeaa4a22432",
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
    return os.getenv("OS") == "Windows_NT" and "grpc_health_probe.exe" or "grpc_health_probe"
end

function installed()
    return payload.present{ executable() }
end

function install()
    local source = tostring(pkginfo.install_file())
    if not os.isfile(source) then
        error("grpc-health-probe: downloaded executable is missing: " .. source)
    end
    local dir = pkginfo.install_dir()
    os.tryrm(dir)
    fs.mkdir_p(dir)
    os.cp(source, dir .. "/" .. executable())
    if executable() == "grpc_health_probe" then
        shell.exec({ "chmod", "+x", dir .. "/" .. executable() })
    end
    payload.require{ executable() }
    return true
end

function config()
    xvm.add("grpc_health_probe", { bindir = pkginfo.install_dir() })
    xvm.add(package.name, { bindir = pkginfo.install_dir(), alias = "grpc_health_probe" })
    return true
end

function uninstall()
    xvm.remove("grpc_health_probe")
    xvm.remove(package.name)
    return true
end
