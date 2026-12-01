-- Official self-contained hub only; no agent or service configuration.
-- Linux amd64 and arm64 builds are static Go binaries with no DT_NEEDED.
package = {
    spec = "2",
    name = "beszel",
    description = "Lightweight server-monitoring hub with historical data, Docker statistics and alerts",
    type = "package",
    licenses = {"MIT"},
    repo = "https://github.com/henrygd/beszel",
    homepage = "https://beszel.dev",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    programs = {"beszel"},
    xvm_enable = true,
    ci = { mirror = true },
    -- Manual updates retain inspection of the embedded hub UI and flat payload layout.
    xpm = {
        linux = {
            ["latest"] = { ref = "0.21.2" },
            ["0.21.2"] = {
                x86_64 = {
                    url = "https://github.com/henrygd/beszel/releases/download/v0.21.2/beszel_linux_amd64.tar.gz",
                    sha256 = "7d0b8d9547e36aa05230763fed3d9b75fb5a72e37b9d813712ba1c0c21fed045",
                },
                aarch64 = {
                    url = "https://github.com/henrygd/beszel/releases/download/v0.21.2/beszel_linux_arm64.tar.gz",
                    sha256 = "884f8b16b80032f2782ceead2cae8aaab020232d7277e724cd17bca2b8ef8327",
                },
            },
        },
        macosx = {
            ["latest"] = { ref = "0.21.2" },
            ["0.21.2"] = {
                x86_64 = {
                    url = "https://github.com/henrygd/beszel/releases/download/v0.21.2/beszel_darwin_amd64.tar.gz",
                    sha256 = "2ae7f5246ea15af07932bb9ca0bc6cd5b873d893e3c5359a3f7156a939b27fd3",
                },
                aarch64 = {
                    url = "https://github.com/henrygd/beszel/releases/download/v0.21.2/beszel_darwin_arm64.tar.gz",
                    sha256 = "4c715c9f3d58c07f9675a7e6619dbf86ea1214e74e162473672f612064dff632",
                },
            },
        },
        windows = {
            ["latest"] = { ref = "0.21.2" },
            ["0.21.2"] = {
                x86_64 = {
                    url = "https://github.com/henrygd/beszel/releases/download/v0.21.2/beszel_windows_amd64.zip",
                    sha256 = "13ab66d24179dd1096140e5528923ee473a59897c90f59342aae55fa8c2e6b79",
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
    if tostring(pkginfo.install_file()):lower():match("%.zip$") then
        return {"beszel.exe"}
    end
    return {"beszel"}
end

function installed()
    return payload.present(required_files())
end

function install()
    if tostring(pkginfo.install_file()):lower():match("%.zip$") then
        payload.unpack()
    else
        -- Flat archives must not pick up another package's shared runtime files.
        os.tryrm(pkginfo.install_dir())
        fs.mkdir_p(pkginfo.install_dir())
        shell.exec({"tar", "-xzf", pkginfo.install_file(), "-C", pkginfo.install_dir()})
    end
    return payload.require(required_files())
end

function config()
    xvm.add("beszel", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("beszel")
    return true
end
