-- Upstream standalone binaries; installation only registers the CLI and never changes mirrors.
package = {
    spec = "2",
    name = "chsrc",
    description = "Command-line source mirror manager for operating systems and development tools",
    homepage = "https://chsrc.run",
    repo = "https://github.com/RubyMetric/chsrc",
    licenses = {"GPL-3.0-or-later"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools"},
    keywords = {"chsrc", "mirror", "source"},
    programs = {"chsrc"},
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/RubyMetric/chsrc/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/RubyMetric/chsrc/releases/download/${tag}/chsrc-x64-linux",
                        aarch64 = "https://github.com/RubyMetric/chsrc/releases/download/${tag}/chsrc-aarch64-linux",
                    },
                    macosx = {
                        x86_64 = "https://github.com/RubyMetric/chsrc/releases/download/${tag}/chsrc-x64-macos",
                        aarch64 = "https://github.com/RubyMetric/chsrc/releases/download/${tag}/chsrc-aarch64-macos",
                    },
                    windows = {
                        x86_64 = "https://github.com/RubyMetric/chsrc/releases/download/${tag}/chsrc-x64-windows.exe",
                        aarch64 = "https://github.com/RubyMetric/chsrc/releases/download/${tag}/chsrc-arm64-windows.exe",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/RubyMetric/chsrc/releases/download/v${version}/chsrc-${arch_alias}-linux",
            ["latest"] = { ref = "0.2.7" },
            ["0.2.7"] = {
                arch_alias = { x86_64 = "x64", aarch64 = "aarch64" },
                sha256 = {
                    x86_64 = "70d236dbd346e969a3d2abe507343eb07419be494ff40fd117cad44c619465d5",
                    aarch64 = "64e176a6cdcfdaa7f25a604ed2be62587d81dfe1e048608302384da1c4063703",
                },
            },
        },
        macosx = {
            source = "https://github.com/RubyMetric/chsrc/releases/download/v${version}/chsrc-${arch_alias}-macos",
            ["latest"] = { ref = "0.2.7" },
            ["0.2.7"] = {
                arch_alias = { x86_64 = "x64", aarch64 = "aarch64" },
                sha256 = {
                    x86_64 = "d512b13df67d11506b3bc9dfa99b9eae8c742864bf5b58bb6743f7593ab9758c",
                    aarch64 = "951c5e4e9073d4f78e4610cce9b4bddb65094d966dc742d9d8931919ed743e8e",
                },
            },
        },
        windows = {
            source = "https://github.com/RubyMetric/chsrc/releases/download/v${version}/chsrc-${arch_alias}-windows.exe",
            ["latest"] = { ref = "0.2.7" },
            ["0.2.7"] = {
                arch_alias = { x86_64 = "x64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "d6ac2e4988bae1a0ab20711e677a85d13006e479c6e13120984e546a3373addf",
                    aarch64 = "3f25fd4693e75bcc0f51fa79df67b113717fdebbb3f376b20ce52f3c3bdc9048",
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

local function executable()
    return pkginfo.install_file():lower():match("%.exe$") and "chsrc.exe" or "chsrc"
end

function installed()
    return payload.present{ executable() }
end

function install()
    local src = pkginfo.install_file()
    if not os.isfile(src) then
        error("chsrc: downloaded binary missing: " .. src)
    end
    local dir = pkginfo.install_dir()
    local exe = executable()
    fs.mkdir_p(dir)
    os.mv(src, dir .. "/" .. exe)
    if exe == "chsrc" then
        system.exec(string.format('chmod +x "%s"', dir .. "/" .. exe))
    end
    payload.require{ exe }
    return true
end

function config()
    xvm.add("chsrc", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("chsrc")
    return true
end
