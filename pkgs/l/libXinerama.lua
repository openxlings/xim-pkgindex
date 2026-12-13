package = {
    spec = "3",

    homepage = "https://www.x.org",
    name = "libXinerama",
    description = "X11 Xinerama extension — multi-monitor screen geometry",

    authors = {"X.Org Foundation"},
    licenses = {"MIT"},
    repo = "https://gitlab.freedesktop.org/xorg/lib/libXinerama",

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"graphics", "lib"},
    keywords = {"libxinerama", "graphics", "x11", "multi-monitor"},

    -- Why this is in the stack at all.
    --
    -- It is not on any DT_NEEDED path: mesa does not need it, and nothing in the
    -- rendering closure does. A toolkit dlopens it to ask how many monitors
    -- there are and where they are. So it appears in no dependency graph derived
    -- from ELF metadata, and the surfaceless probe that was this stack's
    -- acceptance criterion could never miss it.
    --
    -- godot found it: with `graphics` installed it stops adding host library
    -- directories to its RPATH, and then printed
    --   libXinerama.so.1: cannot open shared object file
    -- while still starting, because the failure is non-fatal -- it falls back to
    -- single-screen geometry. A non-fatal dlopen failure is exactly the kind of
    -- gap that survives every test that only asks "did it run".
    extensions = {
        autoupdate = {
            source = "https://github.com/xlings-res/libXinerama/releases",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            x86_64 = "https://github.com/xlings-res/libXinerama/releases/download/${version}/libXinerama-${version}-linux-x86_64.tar.gz",
                            aarch64 = "https://github.com/xlings-res/libXinerama/releases/download/${version}/libXinerama-${version}-linux-aarch64.tar.gz",
                        },
                    },
                    required = true,
                },
                CN = {
                    url = {
                        linux = {
                            x86_64 = "https://gitcode.com/xlings-res/libXinerama/releases/download/${version}/libXinerama-${version}-linux-x86_64.tar.gz",
                            aarch64 = "https://gitcode.com/xlings-res/libXinerama/releases/download/${version}/libXinerama-${version}-linux-aarch64.tar.gz",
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
            deps = { "xim:libX11@>=1.8", "xim:libXext@>=1.3", "xim:glibc" },
            -- elfpatch reads this from each dependency and writes the consumer's
            -- RPATH, which is what makes the stack resolve without anyone
            -- setting LD_LIBRARY_PATH.
            exports = {
                runtime = { libdirs = { "lib" } },
            },
            ["latest"] = { ref = "1.1.5" },
            ["1.1.5"] = {

                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/libXinerama/releases/download/1.1.5/libXinerama-1.1.5-linux-x86_64.tar.gz",
                        CN     = "https://gitcode.com/xlings-res/libXinerama/releases/download/1.1.5/libXinerama-1.1.5-linux-x86_64.tar.gz",
                    },
                    sha256 = "8dfb7eb3459d920f6cc8209ee7db0a1b84cb3b4687f23f7a70442ee5c69802b3",
                },
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/libXinerama/releases/download/1.1.5/libXinerama-1.1.5-linux-aarch64.tar.gz",
                        CN     = "https://gitcode.com/xlings-res/libXinerama/releases/download/1.1.5/libXinerama-1.1.5-linux-aarch64.tar.gz",
                    },
                    sha256 = "c9ebd69e408f8b65247ca384f8e0096af0b036f401bc13b2d6b00db5b0c408a3",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.system")
import("xim.libxpkg.xvm")
import("xim.libxpkg.path")
import("xim.pkgindex.sysroot")
import("xim.pkgindex.selfcontain")

function install()
    local dir = pkginfo.install_dir()

    -- Stamp this payload's own dependency closure onto its libraries, so
    -- they resolve from our payloads and not from the host's ld.so.cache.
    selfcontain.seal(pkginfo.install_dir())

    -- This payload's .pc files were never published; see
    -- sysroot.declare_pkgconfig. Relocate here, declare in config().
    sysroot.relocate_pkgconfig(pkginfo.install_dir(), "lib/pkgconfig")
    return true
end

function config()
    local binding = package.name .. "@" .. pkginfo.version()

    xvm.add(package.name)
    sysroot.declare_libs(pkginfo.install_dir(), "lib", binding, pkginfo.version())

    -- _tree, not declare_headers: this contributes `X11/extensions/Xinerama.h`
    -- to an `X11/` directory eight other packages also write into. Declaring
    -- that directory would place it as one asset -- rename(2) over the sysroot's
    -- copy -- so the last install wins and the others vanish.
    if not sysroot.declare_headers_tree(pkginfo.install_dir(), "include",
                                        "usr/include", binding) then
        sysroot.install_headers_tree(
            path.join(pkginfo.install_dir(), "include"),
            path.join(system.subos_sysrootdir(), "usr", "include"))
    end
    sysroot.declare_pkgconfig(pkginfo.install_dir(), "lib/pkgconfig", binding)

    return true
end

function uninstall()
    xvm.remove(package.name)
    return true
end
