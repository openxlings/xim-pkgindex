-- Official raw executables; hashes verified against checksums.txt and GitHub asset digests.
-- Linux binaries are static. No service, DNS credentials or configuration is installed.
package = {
    spec = "2",
    name = "ddns-updater",
    description = "Dynamic DNS updater with support for many providers and a web UI",
    homepage = "https://github.com/qdm12/ddns-updater",
    authors = {"qdm12"},
    maintainers = {"qdm12"},
    licenses = {"MIT"},
    repo = "https://github.com/qdm12/ddns-updater",
    docs = "https://github.com/qdm12/ddns-updater#readme",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"network", "tools"},
    keywords = {"dns", "ddns", "dynamic-dns"},
    programs = {"ddns-updater"},
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/qdm12/ddns-updater/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/qdm12/ddns-updater/releases/download/${tag}/ddns-updater_${version}_linux_amd64",
                        aarch64 = "https://github.com/qdm12/ddns-updater/releases/download/${tag}/ddns-updater_${version}_linux_arm64",
                    },
                    macosx = {
                        x86_64 = "https://github.com/qdm12/ddns-updater/releases/download/${tag}/ddns-updater_${version}_darwin_amd64",
                        aarch64 = "https://github.com/qdm12/ddns-updater/releases/download/${tag}/ddns-updater_${version}_darwin_arm64",
                    },
                    windows = {
                        x86_64 = "https://github.com/qdm12/ddns-updater/releases/download/${tag}/ddns-updater_${version}_windows_amd64.exe",
                        aarch64 = "https://github.com/qdm12/ddns-updater/releases/download/${tag}/ddns-updater_${version}_windows_arm64.exe",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            ["latest"] = { ref = "2.10.0" },
            ["2.10.0"] = {
                x86_64 = {
                    url = "https://github.com/qdm12/ddns-updater/releases/download/v2.10.0/ddns-updater_2.10.0_linux_amd64",
                    sha256 = "868b9ab40374ea51d5caff09974414d2f9b5d5456e948f98391fdc3a15d51522",
                },
                aarch64 = {
                    url = "https://github.com/qdm12/ddns-updater/releases/download/v2.10.0/ddns-updater_2.10.0_linux_arm64",
                    sha256 = "d7b27ec100c5b04be0c24d9b6586a223991f2511a10561b3b0119557ecf53c84",
                },
            },
        },
        macosx = {
            ["latest"] = { ref = "2.10.0" },
            ["2.10.0"] = {
                x86_64 = {
                    url = "https://github.com/qdm12/ddns-updater/releases/download/v2.10.0/ddns-updater_2.10.0_darwin_amd64",
                    sha256 = "0cf63401a6e60b7f374e489d658f35e8eb7c33bef5d9a9206f1cf4ef372c6c0a",
                },
                aarch64 = {
                    url = "https://github.com/qdm12/ddns-updater/releases/download/v2.10.0/ddns-updater_2.10.0_darwin_arm64",
                    sha256 = "e9ce070cd8410084e2f91dc47d9daa51a95b057ee73d0c122b62ccd9ec11a930",
                },
            },
        },
        windows = {
            ["latest"] = { ref = "2.10.0" },
            ["2.10.0"] = {
                x86_64 = {
                    url = "https://github.com/qdm12/ddns-updater/releases/download/v2.10.0/ddns-updater_2.10.0_windows_amd64.exe",
                    sha256 = "fb6b89f79704573c57677b82d3a0a7b480bc3b22a6edeba446922496094f7db4",
                },
                aarch64 = {
                    url = "https://github.com/qdm12/ddns-updater/releases/download/v2.10.0/ddns-updater_2.10.0_windows_arm64.exe",
                    sha256 = "721cc0bbdf8f0f684b2276a9e0eae8f47610991da03aecb574b5d498f78db3cb",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.libxpkg.fs")
import("xim.pkgindex.payload")
import("xim.pkgindex.shell")

local function executable()
    return pkginfo.platform() == "windows" and "ddns-updater.exe" or "ddns-updater"
end

function installed()
    if payload.present({executable()}) then return pkginfo.version() end
    return false
end

function install()
    local dir = pkginfo.install_dir()
    local name = executable()
    fs.mkdir_p(dir)
    os.cp(pkginfo.install_file(), dir .. "/" .. name)
    if pkginfo.platform() ~= "windows" then
        shell.exec({"chmod", "+x", dir .. "/" .. name})
    end
    payload.require({name})
    return true
end

function config()
    xvm.add("ddns-updater", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("ddns-updater")
    return true
end
