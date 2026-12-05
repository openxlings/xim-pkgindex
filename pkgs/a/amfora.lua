-- Official v1.11.0 single-file binaries, verified against the upstream checksum file.
-- Linux ELFs are static; Windows imports only kernel32.dll. No runtime deps.
-- Upstream has no macOS/Windows aarch64 binary for this release.
package = {
    spec = "2",
    name = "amfora",
    description = "A terminal browser for the Gemini protocol",
    homepage = "https://github.com/makew0rld/amfora",
    authors = {"makeworld"},
    maintainers = {"makew0rld"},
    licenses = {"GPL-3.0"},
    repo = "https://github.com/makew0rld/amfora",
    docs = "https://github.com/makew0rld/amfora/wiki",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"cli", "network"},
    keywords = {"gemini", "browser", "terminal", "gemtext"},
    programs = {"amfora"},
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/makew0rld/amfora/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/makew0rld/amfora/releases/download/${tag}/amfora_${version}_linux_64-bit",
                            aarch64 = "https://github.com/makew0rld/amfora/releases/download/${tag}/amfora_${version}_linux_arm64",
                        },
                        macosx = {
                            x86_64 = "https://github.com/makew0rld/amfora/releases/download/${tag}/amfora_${version}_macOS_64-bit",
                        },
                        windows = {
                            x86_64 = "https://github.com/makew0rld/amfora/releases/download/${tag}/amfora_${version}_windows_64-bit.exe",
                        },
                    },
                },
            },
        },
    },
    xpm = {
        linux = {
            ["latest"] = { ref = "1.11.0" },
            ["1.11.0"] = {
                x86_64 = {
                    url = "https://github.com/makew0rld/amfora/releases/download/v1.11.0/amfora_1.11.0_linux_64-bit",
                    sha256 = "a8ac319fd43af5ea7ce967caa4d3d00d20fca7aa8de0fda30a3e0ddde985b3a3",
                },
                aarch64 = {
                    url = "https://github.com/makew0rld/amfora/releases/download/v1.11.0/amfora_1.11.0_linux_arm64",
                    sha256 = "14eec44cda3ad0fdba1ce795758614e4ad6eec1c6cfbd42b92150197ec10d817",
                },
            },
        },
        macosx = {
            ["latest"] = { ref = "1.11.0" },
            ["1.11.0"] = {
                x86_64 = {
                    url = "https://github.com/makew0rld/amfora/releases/download/v1.11.0/amfora_1.11.0_macOS_64-bit",
                    sha256 = "6de397858dc62a1823043896fd966f11b2129d8d101119efdd88f478e7f091e6",
                },
            },
        },
        windows = {
            ["latest"] = { ref = "1.11.0" },
            ["1.11.0"] = {
                x86_64 = {
                    url = "https://github.com/makew0rld/amfora/releases/download/v1.11.0/amfora_1.11.0_windows_64-bit.exe",
                    sha256 = "63132358baf2bfefdf0724681c7ca3c563e89ece944d982463a1ec1efb992d9b",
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
    return os.getenv("OS") == "Windows_NT" and "amfora.exe" or "amfora"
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
    if name == "amfora" then shell.exec({"chmod", "+x", dir .. "/" .. name}) end
    payload.require({name})
    return true
end

function config()
    xvm.add("amfora", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("amfora")
    return true
end
