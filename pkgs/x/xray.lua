-- Xray-core: official v26.11.9 flat ZIPs, verified against each upstream
-- .zip.dgst SHA2-256 and GitHub release asset digest. All six payloads retain
-- LICENSE, README.md, geoip.dat and geosite.dat beside the executable.
-- Installation only registers the CLI; no service or user config is created.
package = {
    spec = "2",
    name = "xray",
    description = "Xray-core network proxy platform with flexible routing and transport protocols",
    homepage = "https://xtls.github.io/",
    authors = {"XTLS"},
    maintainers = {"https://github.com/XTLS/Xray-core/graphs/contributors"},
    licenses = {"MPL-2.0"},
    repo = "https://github.com/XTLS/Xray-core",
    docs = "https://xtls.github.io/",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"network", "proxy", "tools"},
    keywords = {"xray", "xtls", "proxy", "routing"},
    programs = {"xray"},
    xvm_enable = true,
    extensions = {
        autoupdate = {
            source = "https://github.com/XTLS/Xray-core/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/XTLS/Xray-core/releases/download/${tag}/Xray-linux-64.zip",
                        aarch64 = "https://github.com/XTLS/Xray-core/releases/download/${tag}/Xray-linux-arm64-v8a.zip",
                    },
                    macosx = {
                        x86_64 = "https://github.com/XTLS/Xray-core/releases/download/${tag}/Xray-macos-64.zip",
                        aarch64 = "https://github.com/XTLS/Xray-core/releases/download/${tag}/Xray-macos-arm64-v8a.zip",
                    },
                    windows = {
                        x86_64 = "https://github.com/XTLS/Xray-core/releases/download/${tag}/Xray-windows-64.zip",
                        aarch64 = "https://github.com/XTLS/Xray-core/releases/download/${tag}/Xray-windows-arm64-v8a.zip",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            ["latest"] = { ref = "26.11.9" },
            ["26.11.9"] = {
                x86_64 = {
                    url = "https://github.com/XTLS/Xray-core/releases/download/v26.11.9/Xray-linux-64.zip",
                    sha256 = "b651f7e1d9966ee2c1b1ee1bf8b52c72771824d3065dce96bbc8bcc19ed95f82",
                },
                aarch64 = {
                    url = "https://github.com/XTLS/Xray-core/releases/download/v26.11.9/Xray-linux-arm64-v8a.zip",
                    sha256 = "64ed6858982a7f5eb85d88b811089063bd4f17561f4c8f44e0f1dc8e6f6430be",
                },
            },
        },
        macosx = {
            ["latest"] = { ref = "26.11.9" },
            ["26.11.9"] = {
                x86_64 = {
                    url = "https://github.com/XTLS/Xray-core/releases/download/v26.11.9/Xray-macos-64.zip",
                    sha256 = "488963e676e06f5e48547f9dd38116aaca8de4234959b4272ae8f284e658dfd0",
                },
                aarch64 = {
                    url = "https://github.com/XTLS/Xray-core/releases/download/v26.11.9/Xray-macos-arm64-v8a.zip",
                    sha256 = "233f0c66681cd0726f81a6b2b6ed6a5710869e312047b522e46ed53035bebd26",
                },
            },
        },
        windows = {
            ["latest"] = { ref = "26.11.9" },
            ["26.11.9"] = {
                x86_64 = {
                    url = "https://github.com/XTLS/Xray-core/releases/download/v26.11.9/Xray-windows-64.zip",
                    sha256 = "1262522266337b824f07beb8e1375786b437683b3890105469088f8e17e0a69d",
                },
                aarch64 = {
                    url = "https://github.com/XTLS/Xray-core/releases/download/v26.11.9/Xray-windows-arm64-v8a.zip",
                    sha256 = "9fdd48ff890e54ffdc37f92df9037c940fe4d4f914755b70cc644b97e9678a83",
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

local function required_files(exe)
    local files = { exe, "LICENSE", "README.md", "geoip.dat", "geosite.dat" }
    if exe == "xray.exe" then
        for _, file in ipairs({ "wintun.dll", "LICENSE-Wintun", "xray_no_window.cmd", "xray_no_window.ps1", "xray_no_window.vbs" }) do
            table.insert(files, file)
        end
    end
    return files
end

function installed()
    return payload.present(required_files("xray"))
        or payload.present(required_files("xray.exe"))
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local dir = pkginfo.install_dir()
    local windows = archive:match("Xray%-windows%-") ~= nil
    local exe = windows and "xray.exe" or "xray"
    os.tryrm(dir)
    fs.mkdir_p(dir)
    if windows then
        payload.unpack{}
    else
        -- POSIX release archives are ZIPs too, with no enclosing directory.
        system.exec(string.format('unzip -q -o "%s" -d "%s"', archive, dir))
        system.exec(string.format('chmod +x "%s/%s"', dir, exe))
    end
    payload.require(required_files(exe))
    return true
end

function config()
    xvm.add("xray", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("xray")
    return true
end
