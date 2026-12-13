package = {
    spec = "3",
    homepage = "https://www.gnu.org/software/bison/",
    name = "bison",
    description = "GNU Bison — the parser generator that turns an LALR(1) grammar into a C parser (the GNU yacc)",
    maintainers = {"The Bison authors"},
    licenses = {"GPL-3.0-or-later"},
    repo = "https://git.savannah.gnu.org/cgit/bison.git",
    docs = "https://www.gnu.org/software/bison/manual/",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"build-tool", "gnu", "parser-generator"},
    keywords = {"bison", "yacc", "parser", "gnu", "generator"},
    xvm_enable = true,
    programs = { "bison", "yacc" },

    extensions = {
        autoupdate = {
            source = "https://github.com/xlings-res/bison/releases",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            aarch64 = "https://github.com/xlings-res/bison/releases/download/${version}/bison-${version}-linux-aarch64.tar.gz",
                            x86_64 = "https://github.com/xlings-res/bison/releases/download/${version}/bison-${version}-linux-x86_64.tar.gz",
                        },
                    },
                    required = true,
                },
                CN = {
                    url = {
                        linux = {
                            aarch64 = "https://gitcode.com/xlings-res-1/bison/releases/download/${version}/bison-${version}-linux-aarch64.tar.gz",
                            x86_64 = "https://gitcode.com/xlings-res-1/bison/releases/download/${version}/bison-${version}-linux-x86_64.tar.gz",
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
            -- bison runs m4 on every grammar (configured with `M4=m4`, so it looks the name up on PATH), and needs libc.so.6 only.
            deps = {
                runtime = { "xim:glibc", "xim:m4" },
                build = { "xim:patchelf@0.18.0" },
            },
            ["latest"] = { ref = "3.8.2" },
            ["3.8.2"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/bison/releases/download/3.8.2/bison-3.8.2-linux-x86_64.tar.gz",
                        CN     = "https://gitcode.com/xlings-res-1/bison/releases/download/3.8.2/bison-3.8.2-linux-x86_64.tar.gz",
                    },
                    sha256 = "143a74d79ba77183929e18b86ce0b62f48527deb1d8a5d571d3911304cd5e7fc",
                },
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/bison/releases/download/3.8.2/bison-3.8.2-linux-aarch64.tar.gz",
                        CN     = "https://gitcode.com/xlings-res-1/bison/releases/download/3.8.2/bison-3.8.2-linux-aarch64.tar.gz",
                    },
                    sha256 = "b29246105b989ac25b990a43bcb537cb5892afebaf79660fa1712193852747b2",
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

local programs = { "bison", "yacc" }

-- BISON_PKGDATADIR: where this payload keeps share/bison. The path configure gave the
-- program is /usr/share/bison, a directory of a machine that installs the
-- package, not this one. Named for this version's payload, as the JDKs
-- name JAVA_HOME (pkgs/j/jdk-corretto.lua).
local envs = {}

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
    envs.BISON_PKGDATADIR = path.join(dir, "share", "bison")

    -- The anchor entry (named after the package itself) carries no
    -- `binding`: a node cannot bind to itself. The others bind to it.
    for _, prog in ipairs(programs) do
        if prog == package.name then
            xvm.add(prog, { bindir = bindir, envs = envs })
        else
            xvm.add(prog, { bindir = bindir, binding = binding, envs = envs })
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
