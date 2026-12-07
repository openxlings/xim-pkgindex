-- Manual updates: xpkgindex-update is currently unavailable in the authoring
-- environment, so keep releases hash-verified and update this recipe by review.
-- Linux 1.11.9: all eight bundled ELFs were inspected with readelf -d/-l/-V.
-- Deno needs glibc >= 2.27; Dart >= 2.18; deno_dom and typst-gather >= 2.34.
-- libgcc_s.so.1 needs GCC_4.2.0 at most (provided by gcc-runtime 15.1.0).
-- Pandoc, esbuild, Typst and sass.snapshot have no DT_NEEDED or PT_INTERP.
-- No bundled library satisfies the external glibc/libgcc_s dependencies.
package = {
    spec = "2",
    name = "quarto",
    description = "Open-source scientific and technical publishing system built on Pandoc",
    homepage = "https://quarto.org",
    authors = {"Quarto contributors"},
    licenses = {"MIT"},
    repo = "https://github.com/quarto-dev/quarto-cli",
    docs = "https://quarto.org/docs/",
    type = "package",
    archs = {"x86_64"},
    status = "stable",
    categories = {"tools", "publishing"},
    keywords = {"quarto", "publishing", "markdown", "pandoc"},
    programs = {"quarto"},
    xvm_enable = true,
    ci = { mirror = true },

    xpm = {
        source = "https://github.com/quarto-dev/quarto-cli/releases/download/v${version}/quarto-${version}-linux-amd64.tar.gz",
        linux = {
            deps = {
                runtime = { "xim:glibc@>=2.34", "xim:gcc-runtime@15.1.0" },
            },
            ["latest"] = { ref = "1.11.9" },
            ["1.11.9"] = {
                sha256 = {
                    x86_64 = "9d037baa3b38ffac7217edca1d2e53760b0fab4d5749220740a32056e03a1530",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local function required_files()
    return {
        "bin/quarto",
        "bin/tools/x86_64/deno",
        "bin/tools/x86_64/pandoc",
    }
end

function installed()
    return payload.present(required_files())
end

function install()
    payload.unpack{ extracted = "quarto-" .. pkginfo.version(), strip = 1 }
    return payload.require(required_files())
end

function config()
    xvm.add("quarto", { bindir = pkginfo.install_dir() .. "/bin" })
    return true
end

function uninstall()
    xvm.remove("quarto")
    return true
end
