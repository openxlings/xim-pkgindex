package = {
    spec = "3",
    homepage = "https://www.gnu.org/software/patch/",
    name = "patch",
    description = "GNU patch — it applies a diff to a file: the program `patch -p1` of every build",
    maintainers = {"The Patch authors"},
    licenses = {"GPL-3.0-or-later"},
    repo = "https://git.savannah.gnu.org/cgit/patch.git",
    docs = "https://www.gnu.org/software/patch/manual/",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"build-tool", "gnu", "diff"},
    keywords = {"patch", "diff", "gnu"},
    xvm_enable = true,
    programs = { "patch" },

    extensions = {
        autoupdate = {
            source = "https://github.com/xlings-res/patch/releases",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            aarch64 = "https://github.com/xlings-res/patch/releases/download/${version}/patch-${version}-linux-aarch64.tar.gz",
                            x86_64 = "https://github.com/xlings-res/patch/releases/download/${version}/patch-${version}-linux-x86_64.tar.gz",
                        },
                    },
                    required = true,
                },
                CN = {
                    url = {
                        linux = {
                            aarch64 = "https://gitcode.com/xlings-res-1/patch/releases/download/${version}/patch-${version}-linux-aarch64.tar.gz",
                            x86_64 = "https://gitcode.com/xlings-res-1/patch/releases/download/${version}/patch-${version}-linux-x86_64.tar.gz",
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
            ["latest"] = { ref = "2.8.1" },
            ["2.8.1"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/patch/releases/download/2.8.1/patch-2.8.1-linux-x86_64.tar.gz",
                        CN     = "https://gitcode.com/xlings-res-1/patch/releases/download/2.8.1/patch-2.8.1-linux-x86_64.tar.gz",
                    },
                    sha256 = "7d233bdf1bd6451cfdf5799c12c06826c54f10ce0437532e79c20777eed9c6d1",
                },
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/patch/releases/download/2.8.1/patch-2.8.1-linux-aarch64.tar.gz",
                        CN     = "https://gitcode.com/xlings-res-1/patch/releases/download/2.8.1/patch-2.8.1-linux-aarch64.tar.gz",
                    },
                    sha256 = "f6ada64aeb884b97b7f56db400e6fcfd0472203bfd719c04a48d0fc41b983de0",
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

local programs = { "patch" }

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
