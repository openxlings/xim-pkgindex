package = {
    spec = "3",
    homepage = "https://www.gnu.org/software/m4/",
    name = "m4",
    description = "GNU M4 — the macro processor: it expands macros in text, and is what autotools and bison run on",
    maintainers = {"The M4 authors"},
    licenses = {"GPL-3.0-or-later"},
    repo = "https://git.savannah.gnu.org/cgit/m4.git",
    docs = "https://www.gnu.org/software/m4/manual/",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"build-tool", "gnu", "macro-processor"},
    keywords = {"m4", "macro", "gnu", "autotools"},
    xvm_enable = true,
    programs = { "m4" },

    extensions = {
        autoupdate = {
            source = "https://github.com/xlings-res/m4/releases",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            aarch64 = "https://github.com/xlings-res/m4/releases/download/${version}/m4-${version}-linux-aarch64.tar.gz",
                            x86_64 = "https://github.com/xlings-res/m4/releases/download/${version}/m4-${version}-linux-x86_64.tar.gz",
                        },
                    },
                    required = true,
                },
                CN = {
                    url = {
                        linux = {
                            aarch64 = "https://gitcode.com/xlings-res-1/m4/releases/download/${version}/m4-${version}-linux-aarch64.tar.gz",
                            x86_64 = "https://gitcode.com/xlings-res-1/m4/releases/download/${version}/m4-${version}-linux-x86_64.tar.gz",
                        },
                    },
                    required = true,
                },
            },
            verify = "sha256-sidecar",
        },
    },

    xpm = {
        linux = {
            strip = 1,
            -- Built by the resource factory from upstream's release tarball (the digest in
            -- tools/res/inputs.txt), as the first tier of the graphics stack
            -- (tools/res/graphics/tiers.sh TH), in a container pinned by digest.
            -- The payload needs libc.so.6 only; it was built against the index's glibc.
            deps = {
                runtime = { "xim:glibc" },
                build = { "xim:patchelf@0.18.0" },
            },
            ["latest"] = { ref = "1.4.21" },
            ["1.4.21"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/m4/releases/download/1.4.21/m4-1.4.21-linux-x86_64.tar.gz",
                        CN     = "https://gitcode.com/xlings-res-1/m4/releases/download/1.4.21/m4-1.4.21-linux-x86_64.tar.gz",
                    },
                    sha256 = "b5d7051008a089e8e7eb5a3560e21eb98b4e0de1f27e91486bc66a55ee62f223",
                },
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/m4/releases/download/1.4.21/m4-1.4.21-linux-aarch64.tar.gz",
                        CN     = "https://gitcode.com/xlings-res-1/m4/releases/download/1.4.21/m4-1.4.21-linux-aarch64.tar.gz",
                    },
                    sha256 = "9a9e9b8be77fdf7d5606e529c885749245c8baa2dc835fc1f8ed2d7054dfda11",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.libxpkg.fs")
import("xim.libxpkg.path")
import("xim.pkgindex.sysroot")
import("xim.pkgindex.selfcontain")

local programs = { "m4" }

function install()
    local dir = pkginfo.install_dir()

    -- The payload was built against the index's glibc: stamp its own dependency
    -- closure on its programs and libraries, so they resolve from xlings
    -- payloads and not from the host's ld.so.cache (pkgs/z/zstd.lua).
    selfcontain.seal(dir, { "lib", "bin" })

    return true
end

function config()
    local dir = pkginfo.install_dir()
    local bindir = path.join(dir, "bin")
    local binding = package.name .. "@" .. pkginfo.version()

    -- The anchor entry (named after the package itself) carries no
    -- `binding`: a node cannot bind to itself. The others bind to it.
    for _, prog in ipairs(programs) do
        if prog == package.name then
            xvm.add(prog, { bindir = bindir })
        else
            xvm.add(prog, { bindir = bindir, binding = binding })
        end
    end

    return true
end

function uninstall()
    for _, prog in ipairs(programs) do
        xvm.remove(prog)
    end
    return true
end
