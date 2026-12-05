-- Neovide 0.17.5 ships a single Linux x86_64 tarball. The upstream updater
-- is not declared because xpkgindex-update is unavailable in this authoring
-- environment; versions are maintained manually after verifying release bytes.
package = {
    spec = "2",
    name = "neovide",
    description = "No Nonsense Neovim GUI client",
    homepage = "https://neovide.dev/",
    repo = "https://github.com/neovide/neovide",
    licenses = { "MIT" },
    type = "package",
    archs = { "x86_64" },
    status = "stable",
    categories = { "editor", "gui" },
    keywords = { "neovim", "editor", "gui" },
    programs = { "neovide" },
    xvm_enable = true,
    ci = { mirror = true },

    xpm = {
        linux = {
            deps = {
                runtime = {
                    "xim:glibc@>=2.35",
                    "xim:gcc-runtime",
                    "xim:graphics",
                    "xim:fontconfig",
                    "xim:nvim@>=0.10",
                },
            },
            source = "https://github.com/neovide/neovide/releases/download/${version}/neovide-linux-x86_64.tar.gz",
            ["latest"] = { ref = "0.17.5" },
            ["0.17.5"] = {
                sha256 = { x86_64 = "f6a941d88979a84890a2b39a6877437b232ee80d2fccc51ae4f78f1c9cdc6c24" },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.libxpkg.fs")
import("xim.pkgindex.shell")

function installed()
    return os.isfile(pkginfo.install_dir() .. "/neovide")
end

function install()
    local archive = tostring(pkginfo.install_file())
    local dir = pkginfo.install_dir()
    os.tryrm(dir)
    fs.mkdir_p(dir)
    shell.exec({ "tar", "-xzf", archive, "-C", dir })
    if not os.isfile(dir .. "/neovide") then
        error("neovide: official archive did not extract neovide into " .. dir)
    end
    shell.exec({ "chmod", "+x", dir .. "/neovide" })
    return true
end

function config()
    xvm.add("neovide", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("neovide")
    return true
end
