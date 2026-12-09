package = {
    spec = "3",
    homepage = "http://pkgconf.org/",
    name = "pkgconf",
    description = "pkgconf — the compiler configuration tool every build system asks for as `pkg-config`, with libpkgconf",
    maintainers = {"The pkgconf authors"},
    licenses = {"ISC"},
    repo = "https://github.com/pkgconf/pkgconf",
    docs = "https://github.com/pkgconf/pkgconf/wiki",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"build-tool", "pkg-config"},
    keywords = {"pkgconf", "pkg-config", "build", "compilation"},
    xvm_enable = true,
    programs = { "pkgconf", "pkg-config" },

    extensions = {
        autoupdate = {
            source = "https://github.com/xlings-res/pkgconf/releases",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            aarch64 = "https://github.com/xlings-res/pkgconf/releases/download/${version}/pkgconf-${version}-linux-aarch64.tar.gz",
                            x86_64 = "https://github.com/xlings-res/pkgconf/releases/download/${version}/pkgconf-${version}-linux-x86_64.tar.gz",
                        },
                    },
                    required = true,
                },
                CN = {
                    url = {
                        linux = {
                            aarch64 = "https://gitcode.com/xlings-res-1/pkgconf/releases/download/${version}/pkgconf-${version}-linux-aarch64.tar.gz",
                            x86_64 = "https://gitcode.com/xlings-res-1/pkgconf/releases/download/${version}/pkgconf-${version}-linux-x86_64.tar.gz",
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
            -- libpkgconf.so.8 and the programs need libc.so.6 only. `pkg-config` is a symlink to `pkgconf` (tools/res/graphics/patches/pkgconf-3.0.11-pkg-config-name.patch): configure, meson and cmake all look that name up.
            deps = {
                runtime = { "xim:glibc" },
                build = { "xim:patchelf@0.18.0" },
            },
            exports = {
                runtime = { libdirs = { "lib" } },
            },
            ["latest"] = { ref = "3.0.11" },
            ["3.0.11"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/pkgconf/releases/download/3.0.11/pkgconf-3.0.11-linux-x86_64.tar.gz",
                        CN     = "https://gitcode.com/xlings-res-1/pkgconf/releases/download/3.0.11/pkgconf-3.0.11-linux-x86_64.tar.gz",
                    },
                    sha256 = "8f9da21623802eab2477d8bd02b81b53ecf7debbf3e4557d471e3397ab790821",
                },
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/pkgconf/releases/download/3.0.11/pkgconf-3.0.11-linux-aarch64.tar.gz",
                        CN     = "https://gitcode.com/xlings-res-1/pkgconf/releases/download/3.0.11/pkgconf-3.0.11-linux-aarch64.tar.gz",
                    },
                    sha256 = "d881f5ea06429eecede04367b6a7fe4f0ce660b38cc7856784f781b4cb2cd7f2",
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

local programs = { "pkgconf", "pkg-config" }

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
    sysroot.declare_headers_tree(dir, "include", "usr/include", binding)
    sysroot.declare_pkgconfig(dir, "lib/pkgconfig", binding)
    return true
end

function uninstall()
    for _, prog in ipairs(programs) do
        xvm.remove(prog)
    end
    return true
end
