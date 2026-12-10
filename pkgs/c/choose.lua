-- Official v1.3.7 standalone binaries, verified against GitHub release digests.
-- Linux x86_64 is static musl; macOS ARM64 requires macOS 11+ and system dylibs.
-- Windows x86_64 imports only Windows system DLLs (GNU CRT, no bundled runtime).
-- Upstream has no macOS x86_64 binary. Linux ARM64 is deliberately omitted:
-- its GNU binary requires glibc >= 2.34 and libgcc_s, unlike the static x64 asset.
package = {
    spec = "2",
    name = "choose",
    description = "A human-friendly and fast alternative to cut and sometimes awk",
    homepage = "https://github.com/theryangeary/choose",
    authors = {"Ryan Geary"},
    licenses = {"GPL-3.0-or-later"},
    repo = "https://github.com/theryangeary/choose",
    docs = "https://github.com/theryangeary/choose#readme",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"cli", "tools"},
    keywords = {"choose", "cut", "awk", "text", "filter"},
    programs = {"choose"},
    xvm_enable = true,

    -- Only the official upstream is verified; no resource mirror is assumed.
    extensions = {
        autoupdate = {
            source = "https://github.com/theryangeary/choose/releases",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            x86_64 = "https://github.com/theryangeary/choose/releases/download/${tag}/choose-x86_64-unknown-linux-musl",
                        },
                        macosx = {
                            aarch64 = "https://github.com/theryangeary/choose/releases/download/${tag}/choose-aarch64-apple-darwin",
                        },
                        windows = {
                            x86_64 = "https://github.com/theryangeary/choose/releases/download/${tag}/choose-x86_64-pc-windows-gnu.exe",
                        },
                    },
                    required = true,
                },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/theryangeary/choose/releases/download/v${version}/choose-x86_64-unknown-linux-musl",
            ["latest"] = { ref = "1.3.7" },
            ["1.3.7"] = {
                sha256 = { x86_64 = "f9958b15b9c5e2ed21162dcd21e514b51a03efc8dcbf730546c3dbef8a2eba2a" },
            },
        },
        macosx = {
            source = "https://github.com/theryangeary/choose/releases/download/v${version}/choose-aarch64-apple-darwin",
            ["latest"] = { ref = "1.3.7" },
            ["1.3.7"] = {
                sha256 = { aarch64 = "ba89bf6b9bc180e452699cd33e324407f03c9e081f7894f34b4d17fba1ea74d6" },
            },
        },
        windows = {
            source = "https://github.com/theryangeary/choose/releases/download/v${version}/choose-x86_64-pc-windows-gnu.exe",
            ["latest"] = { ref = "1.3.7" },
            ["1.3.7"] = {
                sha256 = { x86_64 = "9233beade020c3e74854911a15aa973f7dc9f4253abe8856b8c273579a555903" },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.system")
import("xim.libxpkg.xvm")

local function executable()
    return tostring(pkginfo.install_file()):lower():match("%.exe$") and "choose.exe" or "choose"
end

function installed()
    return os.isfile(pkginfo.install_dir() .. "/" .. executable())
end

function install()
    local dir = pkginfo.install_dir()
    local binary = executable()
    local target = dir .. "/" .. binary
    os.tryrm(dir)
    fs.mkdir_p(dir)
    os.mv(pkginfo.install_file(), target)
    if binary == "choose" then
        system.exec(string.format('chmod +x "%s"', target))
    end
    assert(os.isfile(target), "choose: missing executable: " .. target)
    return true
end

function config()
    xvm.add("choose", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("choose")
    return true
end
