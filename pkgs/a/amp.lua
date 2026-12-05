package = {
    spec = "2",
    name = "amp",
    description = "A terminal text editor inspired by Vi, with batteries included",
    type = "package",
    archs = { "x86_64", "aarch64" },
    status = "stable",
    categories = { "editor", "tools" },
    keywords = { "terminal", "editor", "vim", "rust" },
    licenses = { "GPL-3.0-or-later" },
    repo = "https://github.com/jmacdonald/amp",
    homepage = "https://amp.rs",
    programs = { "amp" },
    xvm_enable = true,
    ci = { mirror = true },
    -- Upstream publishes bare binaries, without checksums or asset digests.
    -- These integrity pins are computed from the official 0.7.1 downloads.
    -- Updates remain manual until the updater supports extensionless assets.
    xpm = {
        linux = {
            ["latest"] = { ref = "0.7.1" },
            ["0.7.1"] = {
                x86_64 = {
                    url = "https://github.com/jmacdonald/amp/releases/download/0.7.1/amp-x86_64-unknown-linux-musl",
                    sha256 = "b9d3a1fcbdc683ce680a7c7f4f36570ba6772329fe02232a517659fecab56db3",
                },
            },
        },
        macosx = {
            ["latest"] = { ref = "0.7.1" },
            ["0.7.1"] = {
                aarch64 = {
                    url = "https://github.com/jmacdonald/amp/releases/download/0.7.1/amp-aarch64-apple-darwin",
                    sha256 = "0c81405805dff1671ada5c1d7b17b7bf9439c1bbdb6826326dca92028d7a84df",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")
import("xim.pkgindex.shell")

function installed()
    if payload.present({ "amp" }) then return pkginfo.version() end
end

function install()
    local dir = pkginfo.install_dir()
    os.tryrm(dir)
    os.mkdir(dir)
    os.cp(pkginfo.install_file(), dir .. "/amp")
    shell.exec({ "chmod", "+x", dir .. "/amp" })
    payload.require({ "amp" })
    return true
end

function config()
    xvm.add("amp", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("amp")
    return true
end
