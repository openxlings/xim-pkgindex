-- Manual updates: xpkgindex-update is currently unavailable in the authoring
-- environment, so keep releases hash-verified and update this recipe by review.
-- The official Linux archive bundles Deno and Pandoc; no host runtime deps.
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
