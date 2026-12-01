-- Official raw static Linux executables; no host libc dependency.
package = {
    spec = "2",
    name = "tini",
    description = "A tiny init for containers that forwards signals and reaps zombies",
    type = "package",
    licenses = {"MIT"},
    repo = "https://github.com/krallin/tini",
    homepage = "https://github.com/krallin/tini",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "containers"},
    keywords = {"init", "containers", "signals", "subreaper"},
    programs = {"tini"},
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/krallin/tini/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/krallin/tini/releases/download/${tag}/tini-static-amd64",
                        aarch64 = "https://github.com/krallin/tini/releases/download/${tag}/tini-static-arm64",
                    },
                } },
            },
        },
    },
    xpm = {
        source = "https://github.com/krallin/tini/releases/download/v${version}/tini-static-${arch_alias}",
        linux = {
            ["latest"] = { ref = "0.19.0" },
            ["0.19.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "c5b0666b4cb676901f90dfcb37106783c5fe2077b04590973b885950611b30ee",
                    aarch64 = "eae1d3aa50c48fb23b8cbdf4e369d0910dfc538566bfd09df89a774aa84a48b9",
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

function installed()
    return payload.present({"tini"})
end

function install()
    local source = pkginfo.install_file()
    if not os.isfile(source) then error("tini: missing downloaded binary: " .. source) end
    local dir = pkginfo.install_dir()
    fs.mkdir_p(dir)
    os.cp(source, dir .. "/tini")
    shell.exec({"chmod", "755", dir .. "/tini"})
    return payload.require({"tini"})
end

function config()
    xvm.add("tini", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("tini")
    return true
end
