-- Official plain tuios (pure-Go backend), not tuios-ghostty or other release tools.
-- Flat archives and all five hashes verified against upstream checksums.txt.
package = {
    spec = "2",
    name = "tuios",
    description = "Terminal multiplexer and window manager with modal controls and tiling",
    homepage = "https://tuios.dev",
    repo = "https://github.com/Gaurav-Gosain/tuios",
    docs = "https://github.com/Gaurav-Gosain/tuios/tree/main/docs",
    authors = {"Gaurav Gosain"},
    licenses = {"MIT"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "terminal"},
    keywords = {"tuios", "terminal", "multiplexer", "tiling", "tui"},
    programs = {"tuios"},
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/Gaurav-Gosain/tuios/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/Gaurav-Gosain/tuios/releases/download/${tag}/tuios_${version}_Linux_x86_64.tar.gz",
                        aarch64 = "https://github.com/Gaurav-Gosain/tuios/releases/download/${tag}/tuios_${version}_Linux_arm64.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/Gaurav-Gosain/tuios/releases/download/${tag}/tuios_${version}_Darwin_x86_64.tar.gz",
                        aarch64 = "https://github.com/Gaurav-Gosain/tuios/releases/download/${tag}/tuios_${version}_Darwin_arm64.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/Gaurav-Gosain/tuios/releases/download/${tag}/tuios_${version}_Windows_x86_64.tar.gz",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/Gaurav-Gosain/tuios/releases/download/v${version}/tuios_${version}_Linux_${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.13.3" },
            ["0.13.3"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "7bf679bf35c5585f4f4a21aa3f9e9a270c5143f19c6c0c15c851e4cb149e724c",
                    aarch64 = "e8031f3653766480a4c9da05b57d5ec331b31c022284926126b8dea0f3521225",
                },
            },
        },
        macosx = {
            source = "https://github.com/Gaurav-Gosain/tuios/releases/download/v${version}/tuios_${version}_Darwin_${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.13.3" },
            ["0.13.3"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "fbff539a1dc709173ef9eaa41907fc37e1b9188a38a40e1e0180db9702e1d4b1",
                    aarch64 = "868e62d9a9a710c33eafb453ca7fc41b72acbc871e3023cd5e7d9b8ea3a6dd45",
                },
            },
        },
        windows = {
            source = "https://github.com/Gaurav-Gosain/tuios/releases/download/v${version}/tuios_${version}_Windows_${arch}.tar.gz",
            ["latest"] = { ref = "0.13.3" },
            ["0.13.3"] = {
                sha256 = { x86_64 = "0c1217af004fbb2d5b1867cb16bcf1f75dde7e35b371826dbcfb68e4967c084f" },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.system")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")
import("xim.pkgindex.winpath")

local function required_files()
    local exe = pkginfo.platform() == "windows" and "tuios.exe" or "tuios"
    return {exe, "LICENSE", "README.md", "licenses/sketch/LICENSE", "licenses/sketch/NOTICE"}
end

function installed()
    return payload.present(required_files())
end

function install()
    local archive = tostring(pkginfo.install_file())
    local dir = pkginfo.install_dir()
    if not fs.is_file(archive) then error("tuios: missing archive: " .. archive) end
    fs.remove(dir)
    fs.mkdir_p(dir)
    if pkginfo.platform() == "windows" then
        local root = winpath.native(os.getenv("SystemRoot") or "C:\\Windows"):gsub("\\+$", "")
        -- exec-quoting-ok: cmd.exe must see the absolute system tar as its first token.
        system.exec(string.format('%s\\System32\\tar.exe -xzf "%s" -C "%s"',
            root, winpath.native(archive), winpath.native(dir)))
    else
        system.exec(string.format('tar -xzf "%s" -C "%s"', archive, dir))
        system.exec(string.format('chmod +x "%s/tuios"', dir))
    end
    return payload.require(required_files())
end

function config()
    xvm.add("tuios", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("tuios")
    return true
end
