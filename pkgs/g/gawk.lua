package = {
    spec = "3",
    homepage = "https://www.gnu.org/software/gawk/",
    name = "gawk",
    description = "GNU Awk — the pattern scanning and processing language, the awk of every autotools build",
    maintainers = {"The Gawk authors"},
    licenses = {"GPL-3.0-or-later"},
    repo = "https://git.savannah.gnu.org/cgit/gawk.git",
    docs = "https://www.gnu.org/software/gawk/manual/",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"build-tool", "gnu", "awk"},
    keywords = {"gawk", "awk", "gnu", "text-processing"},
    xvm_enable = true,
    programs = { "gawk" },

    extensions = {
        autoupdate = {
            source = "https://github.com/xlings-res/gawk/releases",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            aarch64 = "https://github.com/xlings-res/gawk/releases/download/${version}/gawk-${version}-linux-aarch64.tar.gz",
                            x86_64 = "https://github.com/xlings-res/gawk/releases/download/${version}/gawk-${version}-linux-x86_64.tar.gz",
                        },
                    },
                    required = true,
                },
                CN = {
                    url = {
                        linux = {
                            aarch64 = "https://gitcode.com/xlings-res-1/gawk/releases/download/${version}/gawk-${version}-linux-aarch64.tar.gz",
                            x86_64 = "https://gitcode.com/xlings-res-1/gawk/releases/download/${version}/gawk-${version}-linux-x86_64.tar.gz",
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
            -- Built without the MPFR extension and without NLS: the payload needs libc.so.6 only.
            deps = {
                runtime = { "xim:glibc" },
                build = { "xim:patchelf@0.18.0" },
            },
            ["latest"] = { ref = "5.4.2" },
            ["5.4.2"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/gawk/releases/download/5.4.2/gawk-5.4.2-linux-x86_64.tar.gz",
                        CN     = "https://gitcode.com/xlings-res-1/gawk/releases/download/5.4.2/gawk-5.4.2-linux-x86_64.tar.gz",
                    },
                    sha256 = "924339a1794702a105b79661bc7dfa81f379b5c46095c88dba08d7a48da8434d",
                },
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/gawk/releases/download/5.4.2/gawk-5.4.2-linux-aarch64.tar.gz",
                        CN     = "https://gitcode.com/xlings-res-1/gawk/releases/download/5.4.2/gawk-5.4.2-linux-aarch64.tar.gz",
                    },
                    sha256 = "f9d28a65a293831c2b5bcfc57beb6c4211fc996d3871ff12c69c67f4efe4736b",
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

local programs = { "gawk" }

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
