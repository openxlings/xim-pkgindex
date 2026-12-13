package = {
    spec = "3",
    homepage = "https://sourceware.org/bzip2/",
    name = "bzip2",
    description = "bzip2 — the block-sorting compressor, its command-line tools and libbz2",
    maintainers = {"Julian Seward"},
    licenses = {"BSD-4-Clause"},
    repo = "https://sourceware.org/git/bzip2.git",
    docs = "https://sourceware.org/bzip2/",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"compression", "lib"},
    keywords = {"bzip2", "bz2", "libbz2", "compression", "lib"},
    xvm_enable = true,
    programs = { "bzip2", "bzip2recover", "bunzip2", "bzcat" },

    extensions = {
        autoupdate = {
            source = "https://github.com/xlings-res/bzip2/releases",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            aarch64 = "https://github.com/xlings-res/bzip2/releases/download/${version}/bzip2-${version}-linux-aarch64.tar.gz",
                            x86_64 = "https://github.com/xlings-res/bzip2/releases/download/${version}/bzip2-${version}-linux-x86_64.tar.gz",
                        },
                    },
                    required = true,
                },
                CN = {
                    url = {
                        linux = {
                            aarch64 = "https://gitcode.com/xlings-res-1/bzip2/releases/download/${version}/bzip2-${version}-linux-aarch64.tar.gz",
                            x86_64 = "https://gitcode.com/xlings-res-1/bzip2/releases/download/${version}/bzip2-${version}-linux-x86_64.tar.gz",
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
            -- bzip2 and its two aliases are one program, linked against libbz2.so.1.0 of this payload (tools/res/graphics/patches/bzip2-1.0.8-shared-library.patch: upstream's Makefile builds no shared library); both need libc.so.6 only.
            deps = {
                runtime = { "xim:glibc" },
                build = { "xim:patchelf@0.18.0" },
            },
            exports = {
                runtime = { libdirs = { "lib" } },
            },
            ["latest"] = { ref = "1.0.8" },
            ["1.0.8"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/bzip2/releases/download/1.0.8/bzip2-1.0.8-linux-x86_64.tar.gz",
                        CN     = "https://gitcode.com/xlings-res-1/bzip2/releases/download/1.0.8/bzip2-1.0.8-linux-x86_64.tar.gz",
                    },
                    sha256 = "9f92919487871dde9f368e591d44ce39080615032d778916015ca36de8b8881f",
                },
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/bzip2/releases/download/1.0.8/bzip2-1.0.8-linux-aarch64.tar.gz",
                        CN     = "https://gitcode.com/xlings-res-1/bzip2/releases/download/1.0.8/bzip2-1.0.8-linux-aarch64.tar.gz",
                    },
                    sha256 = "eee8060879860800aa28d41c935fe1a987be65409e00147cb8b39b1c66bae932",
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

local programs = { "bzip2", "bzip2recover", "bunzip2", "bzcat" }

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

    sysroot.declare_libs(dir, "lib", binding, pkginfo.version())
    sysroot.declare_headers(dir, "include", "usr/include", binding)
    return true
end

function uninstall()
    for _, prog in ipairs(programs) do
        xvm.remove(prog)
    end
    return true
end
