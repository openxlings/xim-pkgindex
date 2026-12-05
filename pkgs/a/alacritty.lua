-- Alacritty: GPU-accelerated terminal emulator.
--
-- The official v0.17.0 release publishes a standalone Windows x86_64
-- portable GUI executable. Its PE imports VCRUNTIME140.dll; install the
-- official xim:vcruntime DLLs beside it for app-local loading.
-- Release updates are manually verified: xpkgindex-update is unavailable in
-- the authoring environment, so no autoupdate source is declared. New
-- versions require fresh asset, architecture and runtime-import verification.
package = {
    spec = "2",
    name = "alacritty",
    description = "GPU-accelerated terminal emulator",
    homepage = "https://alacritty.org/",
    repo = "https://github.com/alacritty/alacritty",
    docs = "https://alacritty.org/config-alacritty.html",
    authors = {"Alacritty contributors"},
    licenses = {"Apache-2.0"},
    type = "package",
    archs = {"x86_64"},
    status = "stable",
    categories = {"terminal", "tools"},
    keywords = {"alacritty", "terminal", "gpu"},
    programs = {"alacritty"},
    xvm_enable = true,
    ci = { mirror = true },

    xpm = {
        windows = {
            deps = { runtime = {"xim:vcruntime"} },
            source = "https://github.com/alacritty/alacritty/releases/download/v${version}/Alacritty-v${version}-portable.exe",
            ["latest"] = { ref = "0.17.0" },
            ["0.17.0"] = {
                sha256 = {
                    x86_64 = "5ad70ddc5c2a2bfe84084a2c4c73558e9360914f035a902d7a69277be7249f1f",
                },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")

function installed()
    return os.isfile(pkginfo.install_dir() .. "/Alacritty.exe")
end

function install()
    local source = pkginfo.install_file()
    local dir = pkginfo.install_dir()
    os.tryrm(dir)
    fs.mkdir_p(dir)
    os.mv(source, dir .. "/Alacritty.exe")

    local crt = assert(pkginfo.dep_install_dir("xim:vcruntime"),
                       "alacritty: xim:vcruntime payload directory is missing")
    local copied = 0
    for _, dll in ipairs(fs.files(crt .. "/bin") or {}) do
        os.cp(dll, dir)
        copied = copied + 1
    end
    if copied == 0 then
        error("alacritty: no CRT DLLs found in " .. crt .. "/bin")
    end
    if not os.isfile(dir .. "/Alacritty.exe") then
        error("alacritty: executable missing after install")
    end
    return true
end

function config()
    xvm.add("alacritty", { bindir = pkginfo.install_dir(), alias = "Alacritty.exe" })
    return true
end

function uninstall()
    xvm.remove("alacritty")
    return true
end
