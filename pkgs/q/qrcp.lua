-- Official flat archives contain qrcp[.exe], LICENSE and README.md.
-- Installation never starts a transfer server or changes firewall/shell settings.
package = {
    spec = "2",
    name = "qrcp",
    description = "Transfer files over HTTP by scanning a terminal QR code",
    homepage = "https://qrcp.sh",
    repo = "https://github.com/claudiodangelis/qrcp",
    docs = "https://github.com/claudiodangelis/qrcp#readme",
    maintainers = {"claudiodangelis"},
    licenses = {"MIT"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"cli", "tools", "network"},
    keywords = {"qrcp", "qr", "transfer", "files", "wifi"},
    programs = {"qrcp"},
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/claudiodangelis/qrcp/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/claudiodangelis/qrcp/releases/download/${tag}/qrcp_${version}_linux_amd64.tar.gz",
                            aarch64 = "https://github.com/claudiodangelis/qrcp/releases/download/${tag}/qrcp_${version}_linux_arm64.tar.gz",
                        },
                        macosx = {
                            x86_64 = "https://github.com/claudiodangelis/qrcp/releases/download/${tag}/qrcp_${version}_darwin_amd64.tar.gz",
                            aarch64 = "https://github.com/claudiodangelis/qrcp/releases/download/${tag}/qrcp_${version}_darwin_arm64.tar.gz",
                        },
                        windows = {
                            x86_64 = "https://github.com/claudiodangelis/qrcp/releases/download/${tag}/qrcp_${version}_windows_amd64.zip",
                            aarch64 = "https://github.com/claudiodangelis/qrcp/releases/download/${tag}/qrcp_${version}_windows_arm64.zip",
                        },
                    },
                },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/claudiodangelis/qrcp/releases/download/v${version}/qrcp_${version}_linux_${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.12.0" },
            ["0.12.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "91f32d52a25b87e1819a00969773714e013ce2750c90ffb198db71584b238c6f",
                    aarch64 = "dff16a1b31648f5fb8a9191cbda2558a3230729b53d1cb4d958be28375f7dbde",
                },
            },
        },
        macosx = {
            source = "https://github.com/claudiodangelis/qrcp/releases/download/v${version}/qrcp_${version}_darwin_${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.12.0" },
            ["0.12.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "11ba9c454b9ecca3c74b9a440eb728d97e69e0bb798a1cf2b769ae515dace038",
                    aarch64 = "e51169e79813a8ad1def738f249ec500357e8b6968311106d5d82d83fc81dc29",
                },
            },
        },
        windows = {
            source = "https://github.com/claudiodangelis/qrcp/releases/download/v${version}/qrcp_${version}_windows_${arch_alias}.zip",
            ["latest"] = { ref = "0.12.0" },
            ["0.12.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "bfdbc7aa1c3136e37186afa335b7c1f8c21a92f8a329dab12815b352811b240c",
                    aarch64 = "38d693db2486a2e2186ee914d3a0a3c2d5290b80e73aafcadfedbb802f519938",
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
    return payload.present({ "qrcp", "LICENSE", "README.md" })
        or payload.present({ "qrcp.exe", "LICENSE", "README.md" })
end

function install()
    local archive = tostring(pkginfo.install_file())
    local dir = pkginfo.install_dir()
    local windows = archive:lower():match("%.zip$") ~= nil
    local exe = windows and "qrcp.exe" or "qrcp"
    if windows then
        payload.unpack{}
    else
        os.tryrm(dir)
        fs.mkdir_p(dir)
        shell.exec({ "tar", "-xzf", archive, "-C", dir })
        shell.exec({ "chmod", "+x", dir .. "/" .. exe })
    end
    payload.require({ exe, "LICENSE", "README.md" })
    return true
end

function config()
    xvm.add("qrcp", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("qrcp")
    return true
end
