-- Only the standalone client is installed; no server, service, or CA setup.
-- Upstream v1.4.1 publishes no Windows ARM64 client archive.
package = {
    spec = "2",
    name = "interactsh-client",
    description = "Interactsh client for generating out-of-band interaction payloads",
    homepage = "https://github.com/projectdiscovery/interactsh",
    repo = "https://github.com/projectdiscovery/interactsh",
    docs = "https://github.com/projectdiscovery/interactsh#interactsh-client",
    maintainers = {"ProjectDiscovery"},
    licenses = {"MIT"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"cli", "security", "tools"},
    keywords = {"interactsh", "oast", "out-of-band", "client"},
    programs = {"interactsh-client"},
    xvm_enable = true,
    ci = { mirror = true },

    extensions = {
        autoupdate = {
            source = "https://github.com/projectdiscovery/interactsh/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/projectdiscovery/interactsh/releases/download/${tag}/interactsh-client_${version}_linux_amd64.zip",
                            aarch64 = "https://github.com/projectdiscovery/interactsh/releases/download/${tag}/interactsh-client_${version}_linux_arm64.zip",
                        },
                        macosx = {
                            x86_64 = "https://github.com/projectdiscovery/interactsh/releases/download/${tag}/interactsh-client_${version}_macOS_amd64.zip",
                            aarch64 = "https://github.com/projectdiscovery/interactsh/releases/download/${tag}/interactsh-client_${version}_macOS_arm64.zip",
                        },
                        windows = {
                            x86_64 = "https://github.com/projectdiscovery/interactsh/releases/download/${tag}/interactsh-client_${version}_windows_amd64.zip",
                        },
                    },
                },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/projectdiscovery/interactsh/releases/download/v${version}/interactsh-client_${version}_linux_${arch_alias}.zip",
            ["latest"] = { ref = "1.4.1" },
            ["1.4.1"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "1b7e2f1c2f61b36b8d3ce9857f0f338ad7dba47c32274465c77e868bcbc5eeeb",
                    aarch64 = "53cb19b97fa39ffe152903f61ca0359a2a98b413e9d1d78250d604f0f4308579",
                },
            },
        },
        macosx = {
            source = "https://github.com/projectdiscovery/interactsh/releases/download/v${version}/interactsh-client_${version}_macOS_${arch_alias}.zip",
            ["latest"] = { ref = "1.4.1" },
            ["1.4.1"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "699b387c510b4676f5a35b300e8cae3a1e7b2d6e5e033d7cb467a74af6b25786",
                    aarch64 = "e5087016fc7401e21d8fa32e87a2946b290bee5793c6ccb33dbe06d2f93bbd29",
                },
            },
        },
        windows = {
            source = "https://github.com/projectdiscovery/interactsh/releases/download/v${version}/interactsh-client_${version}_windows_amd64.zip",
            ["latest"] = { ref = "1.4.1" },
            ["1.4.1"] = {
                sha256 = {
                    x86_64 = "fba02aa31b223975cfd01958b417f8c270777d60bebef3fb606ba0c6983e8d4d",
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

local function required_files()
    local exe = pkginfo.platform() == "windows" and "interactsh-client.exe" or "interactsh-client"
    return { exe, "LICENSE.md", "README.md" }
end

function installed()
    return payload.present(required_files())
end

function install()
    local archive = tostring(pkginfo.install_file())
    local dir = pkginfo.install_dir()
    if pkginfo.platform() == "windows" then
        payload.unpack{}
    else
        -- Flat upstream zips: extract into this version, not the shared runtime.
        os.tryrm(dir)
        fs.mkdir_p(dir)
        shell.exec({ "unzip", "-oq", archive, "-d", dir })
        shell.exec({ "chmod", "+x", dir .. "/interactsh-client" })
    end
    return payload.require(required_files())
end

function config()
    xvm.add("interactsh-client", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("interactsh-client")
    return true
end
