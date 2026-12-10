package = {
    spec = "3",
    homepage = "https://www.darwinsys.com/file/",
    name = "file",
    description = "file — it tells a file's type from its contents, and libmagic, the database engine it runs on",
    maintainers = {"Ian F. Darwin and Christos Zoulas"},
    licenses = {"BSD-2-Clause"},
    repo = "https://github.com/file/file",
    docs = "https://man7.org/linux/man-pages/man1/file.1.html",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "lib"},
    keywords = {"file", "magic", "libmagic", "mime", "type"},
    xvm_enable = true,
    programs = { "file" },

    extensions = {
        autoupdate = {
            source = "https://github.com/xlings-res/file/releases",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            aarch64 = "https://github.com/xlings-res/file/releases/download/${version}/file-${version}-linux-aarch64.tar.gz",
                            x86_64 = "https://github.com/xlings-res/file/releases/download/${version}/file-${version}-linux-x86_64.tar.gz",
                        },
                    },
                    required = true,
                },
                CN = {
                    url = {
                        linux = {
                            aarch64 = "https://gitcode.com/xlings-res-1/file/releases/download/${version}/file-${version}-linux-aarch64.tar.gz",
                            x86_64 = "https://gitcode.com/xlings-res-1/file/releases/download/${version}/file-${version}-linux-x86_64.tar.gz",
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
            -- file and libmagic.so.1 need libc.so.6 and libz.so.1 (built with zlib and without bzlib, lzma, lzip and seccomp); the magic database is read through MAGIC.
            deps = {
                runtime = { "xim:glibc", "xim:zlib" },
                build = { "xim:patchelf@0.18.0" },
            },
            exports = {
                runtime = { libdirs = { "lib" } },
            },
            ["latest"] = { ref = "5.47" },
            ["5.47"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/file/releases/download/5.47/file-5.47-linux-x86_64.tar.gz",
                        CN     = "https://gitcode.com/xlings-res-1/file/releases/download/5.47/file-5.47-linux-x86_64.tar.gz",
                    },
                    sha256 = "950b9ab338d948eca472f74b4f033b34dae4965869e3440f801566ca76984204",
                },
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/file/releases/download/5.47/file-5.47-linux-aarch64.tar.gz",
                        CN     = "https://gitcode.com/xlings-res-1/file/releases/download/5.47/file-5.47-linux-aarch64.tar.gz",
                    },
                    sha256 = "ef144571b1b73a5738c23448f2ba5de6a1cf90fbbe0a89c2b1124565f3fcd029",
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

local programs = { "file" }

-- MAGIC: where this payload keeps share/misc/magic. The path configure gave the
-- program is /usr/share/misc/magic, a directory of a machine that installs the
-- package, not this one. Named for this version's payload, as the JDKs
-- name JAVA_HOME (pkgs/j/jdk-corretto.lua).
local envs = {}

function install()
    local dir = pkginfo.install_dir()

    -- The payload was built against the index's glibc: stamp its own dependency
    -- closure on its programs and libraries, so they resolve from xlings
    -- payloads and not from the host's ld.so.cache (pkgs/z/zstd.lua).
    selfcontain.seal(dir, { "lib", "bin" })

    sysroot.relocate_pkgconfig(dir, "lib/pkgconfig")
    return true
end

function config()
    local dir = pkginfo.install_dir()
    local bindir = path.join(dir, "bin")
    local binding = package.name .. "@" .. pkginfo.version()
    envs.MAGIC = path.join(dir, "share", "misc", "magic")

    -- The anchor entry (named after the package itself) carries no
    -- `binding`: a node cannot bind to itself. The others bind to it.
    for _, prog in ipairs(programs) do
        if prog == package.name then
            xvm.add(prog, { bindir = bindir, envs = envs })
        else
            xvm.add(prog, { bindir = bindir, binding = binding, envs = envs })
        end
    end

    sysroot.declare_libs(dir, "lib", binding, pkginfo.version())
    sysroot.declare_headers(dir, "include", "usr/include", binding)
    sysroot.declare_pkgconfig(dir, "lib/pkgconfig", binding)
    -- The magic database is projected into the subos view; MAGIC names it,
    -- and every shim above carries the variable (xvm.add's envs).
    if xvm.files then
        xvm.files{ src = "share/misc/magic", dst = "share/misc/magic", binding = binding }
    end

    return true
end

function uninstall()
    for _, prog in ipairs(programs) do
        xvm.remove(prog)
    end
    return true
end
