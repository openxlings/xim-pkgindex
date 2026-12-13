package = {
    spec = "3",

    homepage = "https://www.x.org",
    name = "libXrandr",
    description = "X Resize, Rotate and Reflect extension library",

    authors = {"X.Org Foundation"},
    licenses = {"MIT"},
    repo = "https://gitlab.freedesktop.org/xorg/lib/libXrandr",

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"graphics", "lib"},
    keywords = {"libxrandr", "graphics", "x11"},

    extensions = {
        autoupdate = {
            source = "https://github.com/xlings-res/libXrandr/releases",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            x86_64 = "https://github.com/xlings-res/libXrandr/releases/download/${version}/libXrandr-${version}-linux-x86_64.tar.gz",
                            aarch64 = "https://github.com/xlings-res/libXrandr/releases/download/${version}/libXrandr-${version}-linux-aarch64.tar.gz",
                        },
                    },
                    required = true,
                },
                CN = {
                    url = {
                        linux = {
                            x86_64 = "https://gitcode.com/xlings-res/libXrandr/releases/download/${version}/libXrandr-${version}-linux-x86_64.tar.gz",
                            aarch64 = "https://gitcode.com/xlings-res/libXrandr/releases/download/${version}/libXrandr-${version}-linux-aarch64.tar.gz",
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
            deps = { "xim:libXext@>=1.3", "xim:libXrender@>=0.9", "xim:glibc", "xim:libX11" },
            -- elfpatch reads this from each dependency and writes the consumer's
            -- RPATH, which is what makes the stack resolve without anyone
            -- setting LD_LIBRARY_PATH. Same mechanism `gcc-runtime` uses.
            exports = {
                runtime = { libdirs = { "lib" } },
            },
            ["latest"] = { ref = "1.5.4" },
            ["1.5.4"] = {

                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/libXrandr/releases/download/1.5.4/libXrandr-1.5.4-linux-x86_64.tar.gz",
                        CN     = "https://gitcode.com/xlings-res/libXrandr/releases/download/1.5.4/libXrandr-1.5.4-linux-x86_64.tar.gz",
                    },
                    sha256 = "ddb17e5c345aa4f28127ccea61d8489b709d53f744ae05755c7808a813a8540a",
                },
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/libXrandr/releases/download/1.5.4/libXrandr-1.5.4-linux-aarch64.tar.gz",
                        CN     = "https://gitcode.com/xlings-res/libXrandr/releases/download/1.5.4/libXrandr-1.5.4-linux-aarch64.tar.gz",
                    },
                    sha256 = "a88798084314d2fca51d3a9e1969ccd784f30900b15f7a628d7b78f3b8fe2e75",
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

    -- Headers into the subos sysroot, so a compiler in this subos can build
    -- against this package, not only run it. Declared rather than copied, so
    -- xlings removes them with the package.
    --
    -- _tree, not declare_headers: eight packages in this stack contribute to
    -- one `X11/`, and declaring that directory places it as a single asset --
    -- rename(2) over the sysroot's copy, so the last install wins and the
    -- other seven vanish. See libs/sysroot.lua for why neither of the
    -- non-recursive helpers can express a shared namespace.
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
