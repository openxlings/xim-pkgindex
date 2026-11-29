-- Official, non-AVX single-file binaries. Installing the CLI does not configure
-- a proxy, start a service, or change networking or firewall settings.
package = {
    spec = "2",
    name = "hysteria",
    description = "Fast QUIC-based proxy command-line client and server",
    homepage = "https://hysteria.network/",
    repo = "https://github.com/HyNetworks/hysteria",
    docs = "https://v2.hysteria.network/",
    licenses = {"MIT"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"cli", "network"},
    keywords = {"hysteria", "proxy", "quic"},
    programs = {"hysteria"},
    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/HyNetworks/hysteria/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/HyNetworks/hysteria/releases/download/${tag}/hysteria-linux-amd64",
                        aarch64 = "https://github.com/HyNetworks/hysteria/releases/download/${tag}/hysteria-linux-arm64",
                    },
                    macosx = {
                        x86_64 = "https://github.com/HyNetworks/hysteria/releases/download/${tag}/hysteria-darwin-amd64",
                        aarch64 = "https://github.com/HyNetworks/hysteria/releases/download/${tag}/hysteria-darwin-arm64",
                    },
                    windows = {
                        x86_64 = "https://github.com/HyNetworks/hysteria/releases/download/${tag}/hysteria-windows-amd64.exe",
                        aarch64 = "https://github.com/HyNetworks/hysteria/releases/download/${tag}/hysteria-windows-arm64.exe",
                    },
                } },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/HyNetworks/hysteria/releases/download/app/v${version}/hysteria-linux-${arch_alias}",
            ["latest"] = { ref = "2.14.0" },
            ["2.14.0"] = {
                arch_alias = {x86_64 = "amd64", aarch64 = "arm64"},
                sha256 = {
                    x86_64 = "fc25edff9948708cb00a4ff01f3bccde677660aca050133bb1ad46c6860362d2",
                    aarch64 = "e7c52241299fe85aba11e9d36e85d8d88ddbb5799ac0e33d272219d20e313bab",
                },
            },
        },
        macosx = {
            source = "https://github.com/HyNetworks/hysteria/releases/download/app/v${version}/hysteria-darwin-${arch_alias}",
            ["latest"] = { ref = "2.14.0" },
            ["2.14.0"] = {
                arch_alias = {x86_64 = "amd64", aarch64 = "arm64"},
                sha256 = {
                    x86_64 = "37a3ef3649b5a8fd24799b285d413b1d38afa71e2c4c1d564efe3c3b65880efe",
                    aarch64 = "c68aa6677f15e572f997b346bcdf193b45a9dc9071b7e9555efffc8694c5ec05",
                },
            },
        },
        windows = {
            source = "https://github.com/HyNetworks/hysteria/releases/download/app/v${version}/hysteria-windows-${arch_alias}.exe",
            ["latest"] = { ref = "2.14.0" },
            ["2.14.0"] = {
                arch_alias = {x86_64 = "amd64", aarch64 = "arm64"},
                sha256 = {
                    x86_64 = "6ee18e99f826670a249ad20400c536900cb6fb5369237e30768df9032ac92d80",
                    aarch64 = "04d0e6cdde5cd6dc41f023e5f645ce76212f2f31d1d08d69a6f0cdba4c0b9c75",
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
    return payload.present({"hysteria"}) or payload.present({"hysteria.exe"})
end

function install()
    local src = tostring(pkginfo.install_file())
    if not os.isfile(src) then
        error("hysteria: downloaded binary missing at " .. src)
    end
    local exe = src:lower():match("%.exe$") and "hysteria.exe" or "hysteria"
    local dir = pkginfo.install_dir()
    os.tryrm(dir)
    fs.mkdir_p(dir)
    os.mv(src, dir .. "/" .. exe)
    if exe == "hysteria" then
        system.exec(string.format('chmod +x "%s"', dir .. "/" .. exe))
    end
    payload.require({exe})
    return true
end

function config()
    xvm.add("hysteria", {bindir = pkginfo.install_dir()})
    return true
end

function uninstall()
    xvm.remove("hysteria")
    return true
end
