-- Official archives contain presenterm-<version>/{presenterm[.exe],LICENSE,README.md}.
-- SHA256 values are GitHub release asset digests, also checked against downloads.
-- Linux uses upstream's static musl builds. Windows imports VCRUNTIME140.dll,
-- supplied app-locally by xim:vcruntime; no machine-wide installer is run.
package = {
    spec = "2",
    name = "presenterm",
    description = "A terminal slideshow tool that renders Markdown presentations",
    homepage = "https://github.com/mfontanini/presenterm",
    repo = "https://github.com/mfontanini/presenterm",
    docs = "https://mfontanini.github.io/presenterm/",
    authors = { "Matias Fontanini" },
    maintainers = { "FarnaHerry" },
    licenses = { "BSD-2-Clause" },
    type = "package",
    archs = { "x86_64", "aarch64" },
    status = "stable",
    categories = { "tools", "presentation" },
    keywords = { "markdown", "slides", "terminal", "tui" },
    programs = { "presenterm" },
    xvm_enable = true,
    xpm = {
        linux = {
            source = "https://github.com/mfontanini/presenterm/releases/download/v${version}/presenterm-${version}-${arch}-unknown-linux-musl.tar.gz",
            ["latest"] = { ref = "0.16.1" },
            ["0.16.1"] = {
                sha256 = {
                    x86_64 = "87512d7c88c3d961c7687aca3519f83c2b7611a550cf769c67c6f7948e8b8f54",
                    aarch64 = "c03c3744609d61587aac9dda4f431912748bd70d88d4fa6c0440b079001c64c3",
                },
            },
        },
        macosx = {
            source = "https://github.com/mfontanini/presenterm/releases/download/v${version}/presenterm-${version}-${arch}-apple-darwin.tar.gz",
            ["latest"] = { ref = "0.16.1" },
            ["0.16.1"] = {
                sha256 = {
                    x86_64 = "7f923d83349654c560e64dc6d0a4b6ab31d885e8f07e1732d0f60fc9f606e895",
                    aarch64 = "56f8b25c24f9c37b06ac4b3004a2c70a2c03d81ddf7a8aa8766ae8997eeb4573",
                },
            },
        },
        windows = {
            deps = { runtime = { "xim:vcruntime" } },
            source = "https://github.com/mfontanini/presenterm/releases/download/v${version}/presenterm-${version}-${arch}-pc-windows-msvc.zip",
            ["latest"] = { ref = "0.16.1" },
            ["0.16.1"] = {
                sha256 = {
                    x86_64 = "301bc9111db499cb79fb305048b1aad56d3fe91b2c713396fed60ec0c1d2c90c",
                },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local function required_files()
    if tostring(pkginfo.install_file()):match("%.zip$") then
        local files = { "presenterm.exe", "LICENSE", "README.md" }
        local crt = assert(pkginfo.dep_install_dir("xim:vcruntime"),
                           "presenterm: xim:vcruntime payload directory is missing")
        local dlls = fs.files(crt .. "/bin") or {}
        assert(#dlls > 0, "presenterm: xim:vcruntime contains no runtime files")
        for _, dll in ipairs(dlls) do
            files[#files + 1] = dll:gsub("\\", "/"):match("([^/]+)$")
        end
        return files
    end
    return { "presenterm", "LICENSE", "README.md" }
end

function installed()
    return payload.present(required_files())
end

function install()
    payload.unpack{ extracted = "presenterm-" .. pkginfo.version(), strip = 1 }
    if tostring(pkginfo.install_file()):match("%.zip$") then
        local crt = assert(pkginfo.dep_install_dir("xim:vcruntime"),
                           "presenterm: xim:vcruntime payload directory is missing")
        for _, dll in ipairs(fs.files(crt .. "/bin") or {}) do
            os.cp(dll, pkginfo.install_dir())
        end
    end
    payload.require(required_files())
    return true
end

function config()
    xvm.add("presenterm", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("presenterm")
    return true
end
