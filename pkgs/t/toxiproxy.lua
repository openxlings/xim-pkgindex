package = {
    spec = "2",
    name = "toxiproxy",
    description = "TCP proxy for simulating network conditions and resiliency testing",
    homepage = "https://github.com/Shopify/toxiproxy",
    authors = {"Shopify"},
    maintainers = {"https://github.com/Shopify/toxiproxy/graphs/contributors"},
    licenses = {"MIT"},
    repo = "https://github.com/Shopify/toxiproxy",
    docs = "https://github.com/Shopify/toxiproxy#readme",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"network", "testing", "developer-tools"},
    keywords = {"toxiproxy", "tcp", "proxy", "chaos", "resilience"},
    programs = {"toxiproxy-server", "toxiproxy-cli"},
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/Shopify/toxiproxy/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/Shopify/toxiproxy/releases/download/${tag}/toxiproxy_${version}_linux_amd64.tar.gz",
                        aarch64 = "https://github.com/Shopify/toxiproxy/releases/download/${tag}/toxiproxy_${version}_linux_arm64.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/Shopify/toxiproxy/releases/download/${tag}/toxiproxy_${version}_darwin_amd64.tar.gz",
                        aarch64 = "https://github.com/Shopify/toxiproxy/releases/download/${tag}/toxiproxy_${version}_darwin_arm64.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/Shopify/toxiproxy/releases/download/${tag}/toxiproxy_${version}_windows_amd64.tar.gz",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/Shopify/toxiproxy/releases/download/v${version}/toxiproxy_${version}_linux_${arch_alias}.tar.gz",
            ["latest"] = { ref = "2.13.0" },
            ["2.13.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "08fd7b3d677bd11358d16a5ce8fd9e1a08f69aa24984bc16781c84200d6b3b4d",
                    aarch64 = "57f19b56ce146aa4e65e5363e42d8fd61bd01f586f710b9b4f75dbf27eeb99f0",
                },
            },
        },
        macosx = {
            source = "https://github.com/Shopify/toxiproxy/releases/download/v${version}/toxiproxy_${version}_darwin_${arch_alias}.tar.gz",
            ["latest"] = { ref = "2.13.0" },
            ["2.13.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "00aa04549b98d158b5aa9c72eb1d6e269f7baffae50adfb626074ff708421c65",
                    aarch64 = "0890e2eef1ed4d269411a8eca591112b7401f61b04c7abc5c7d0cb2da33e2484",
                },
            },
        },
        windows = {
            source = "https://github.com/Shopify/toxiproxy/releases/download/v${version}/toxiproxy_${version}_windows_${arch_alias}.tar.gz",
            ["latest"] = { ref = "2.13.0" },
            ["2.13.0"] = {
                arch_alias = { x86_64 = "amd64" },
                sha256 = {
                    x86_64 = "0467f312fca8a0d812832e49b8655b8c1959bec1adf7671c0a078896ffd4bcec",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.libxpkg.fs")
import("xim.libxpkg.system")
import("xim.pkgindex.winpath")
import("xim.pkgindex.payload")
local BINARIES = {"toxiproxy-server", "toxiproxy-cli"}
local WINDOWS_BINARIES = {"toxiproxy-server.exe", "toxiproxy-cli.exe"}

local function payload_files(names)
    local files = {"LICENSE"}
    for _, name in ipairs(names) do
        table.insert(files, name)
    end
    return files
end

function installed()
    return payload.present(payload_files(BINARIES)) or payload.present(payload_files(WINDOWS_BINARIES))
end

function install()
    local archive = tostring(pkginfo.install_file() or "")
    if archive == "" or not os.isfile(archive) then
        error("toxiproxy: release archive is missing: " .. archive)
    end

    local dir = pkginfo.install_dir()
    os.tryrm(dir)
    fs.mkdir_p(dir)
    if os.getenv("OS") == "Windows_NT" then
        local sysroot = winpath.native(os.getenv("SystemRoot") or "C:\\Windows"):gsub("\\+$", "")
        local tar = sysroot .. "\\System32\\tar.exe"
        system.exec(string.format('"%s" -xzf "%s" -C "%s"',
            tar, winpath.native(archive), winpath.native(dir)))
    else
        system.exec(string.format('tar -xzf "%s" -C "%s"', archive, dir))
    end

    local names = os.isfile(dir .. "/toxiproxy-server.exe") and WINDOWS_BINARIES or BINARIES
    payload.require(payload_files(names))
    return true
end
function config()
    xvm.add("toxiproxy-server", { bindir = pkginfo.install_dir() })
    xvm.add("toxiproxy-cli", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("toxiproxy-server")
    xvm.remove("toxiproxy-cli")
    return true
end
