-- slides - a terminal Markdown presentation tool.
--
-- Upstream v0.9.0 (the latest published release) provides Linux and macOS
-- archives for x86_64 and aarch64. Each archive contains a flat `slides`
-- binary, LICENSE, and README; there is no Windows release asset.

package = {
    spec = "2",

    name = "slides",
    description = "A terminal-based Markdown presentation tool",
    homepage = "https://maaslalani.com/slides/",
    authors = {"maaslalani"},
    maintainers = {"maaslalani"},
    licenses = {"MIT"},
    repo = "https://github.com/maaslalani/slides",
    docs = "https://github.com/maaslalani/slides#readme",

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"cli", "presentation", "tools"},
    keywords = {"slides", "markdown", "presentation", "terminal", "tui"},

    programs = {"slides"},
    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/maaslalani/slides/releases",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            x86_64 = "https://github.com/maaslalani/slides/releases/download/${tag}/slides_${version}_linux_amd64.tar.gz",
                            aarch64 = "https://github.com/maaslalani/slides/releases/download/${tag}/slides_${version}_linux_arm64.tar.gz",
                        },
                        macosx = {
                            x86_64 = "https://github.com/maaslalani/slides/releases/download/${tag}/slides_${version}_darwin_amd64.tar.gz",
                            aarch64 = "https://github.com/maaslalani/slides/releases/download/${tag}/slides_${version}_darwin_arm64.tar.gz",
                        },
                    },
                    required = true,
                },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/maaslalani/slides/releases/download/v${version}/slides_${version}_linux_${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.9.0" },
            ["0.9.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "3ceccd36310d6f9e0db4983acff5248c7a03d168c6ff7d90dee89448d9083235",
                    aarch64 = "00a84b2ccd12554bd27983ba46dbdab3542d4af6e4858e1929c7f93785880768",
                },
            },
        },
        macosx = {
            source = "https://github.com/maaslalani/slides/releases/download/v${version}/slides_${version}_darwin_${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.9.0" },
            ["0.9.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "033467b54bc3b1630b2e95bbfb7c0d168e162255e1c343df72744bc95369547c",
                    aarch64 = "fdbecb4f6066dfed2c5ab076ccaf692a4cd7bb4bb6db31a77a7cb81f0eb6ab32",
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

function installed()
    return payload.present({"slides"})
end

function install()
    local archive = tostring(pkginfo.install_file() or "")
    if archive == "" then
        error("slides: install_file is empty")
    end

    local normalized = archive:gsub("\\", "/")
    local parent = normalized:match("^(.*)/[^/]+$") or "."
    local extracted = parent .. "/slides"
    local dir = pkginfo.install_dir()

    os.tryrm(dir)
    fs.mkdir_p(dir)

    -- xlings may have extracted this flat archive beside the download already.
    -- Move only our executable so unrelated files in the shared cache cannot
    -- become part of this package.
    if os.isfile(extracted) then
        os.mv(extracted, dir .. "/slides")
    elseif os.isfile(archive) then
        system.exec(string.format([[tar -xzf "%s" -C "%s"]], normalized, dir))
    else
        error("slides: neither archive nor pre-extracted binary exists: " .. archive)
    end

    if os.isfile(dir .. "/slides") then
        system.exec(string.format([[chmod +x "%s"]], dir .. "/slides"))
    end
    payload.require({"slides"})
    return true
end

function config()
    xvm.add("slides", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("slides")
    return true
end
