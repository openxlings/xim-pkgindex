-- Upstream bundles all targets in one ZIP. Only the native-verified Linux
-- x86_64 musl member is exposed; it has no dynamic runtime dependencies.
package = {
    spec = "2",
    name = "bacon",
    description = "Background code checker for Rust and other languages",
    type = "package",
    authors = { "Denys Séguret" },
    licenses = { "AGPL-3.0" },
    repo = "https://github.com/Canop/bacon",
    homepage = "https://dystroy.org/bacon/",
    archs = { "x86_64" },
    status = "stable",
    categories = { "development", "tools" },
    keywords = { "rust", "checker", "watch", "bacon" },
    programs = { "bacon" },
    xvm_enable = true,
    ci = { mirror = true },

    -- Composite archive member layout is manually verified for each update.
    xpm = {
        source = "https://github.com/Canop/bacon/releases/download/v${version}/bacon_${version}.zip",
        linux = {
            deps = { build = { "xim:7zip" } },
            ["latest"] = { ref = "3.26.0" },
            ["3.26.0"] = {
                sha256 = {
                    x86_64 = "a23260e9f23f63b2363830f15c685da4032477d55258d9e646c39f9680f3f75a",
                },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.shell")

function installed()
    return os.isfile(pkginfo.install_dir() .. "/bacon")
end

function install()
    local dir = pkginfo.install_dir()
    local sevenzip = assert(pkginfo.build_dep("7zip"), "bacon: missing xim:7zip build dependency")
    fs.mkdir_p(dir)
    shell.exec({ sevenzip.path .. "/7zz", "e", "-y", "-o" .. dir,
        pkginfo.install_file(), "x86_64-unknown-linux-musl/bacon" })
    assert(os.isfile(dir .. "/bacon"), "bacon: missing x86_64 Linux musl program")
    shell.exec({ "chmod", "+x", dir .. "/bacon" })
    return true
end

function config()
    xvm.add("bacon", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("bacon")
    return true
end
