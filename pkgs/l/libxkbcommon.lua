package = {
    spec = "2",

    homepage = "https://xkbcommon.org",
    name = "libxkbcommon",
    description = "Keymap handling library for Wayland and X11 clients",

    authors = {"xkbcommon contributors"},
    licenses = {"MIT"},
    repo = "https://github.com/xkbcommon/libxkbcommon",

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"graphics", "lib"},
    keywords = {"libxkbcommon", "graphics", "x11"},

    extensions = {
        autoupdate = {
            source = "https://github.com/xlings-res/libxkbcommon/releases",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            x86_64 = "https://github.com/xlings-res/libxkbcommon/releases/download/${version}/libxkbcommon-${version}-linux-x86_64.tar.gz",
                            aarch64 = "https://github.com/xlings-res/libxkbcommon/releases/download/${version}/libxkbcommon-${version}-linux-aarch64.tar.gz",
                        },
                    },
                    required = true,
                },
                CN = {
                    url = {
                        linux = {
                            x86_64 = "https://gitcode.com/xlings-res/libxkbcommon/releases/download/${version}/libxkbcommon-${version}-linux-x86_64.tar.gz",
                            aarch64 = "https://gitcode.com/xlings-res/libxkbcommon/releases/download/${version}/libxkbcommon-${version}-linux-aarch64.tar.gz",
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
            deps = { "xim:glibc", "xim:libxcb" },
            -- elfpatch reads this from each dependency and writes the consumer's
            -- RPATH, which is what makes the stack resolve without anyone
            -- setting LD_LIBRARY_PATH. Same mechanism `gcc-runtime` uses.
            exports = {
                runtime = { libdirs = { "lib" } },
            },
            ["latest"] = { ref = "1.7.0" },
            ["1.7.0"] = {

                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/libxkbcommon/releases/download/1.7.0/libxkbcommon-1.7.0-linux-x86_64.tar.gz",
                        CN     = "https://gitcode.com/xlings-res/libxkbcommon/releases/download/1.7.0/libxkbcommon-1.7.0-linux-x86_64.tar.gz",
                    },
                    sha256 = "d493b37955b7bd7c24c94d8481a44a933ac462accb2c699e80e312c3bb5a8425",
                },
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/libxkbcommon/releases/download/1.7.0/libxkbcommon-1.7.0-linux-aarch64.tar.gz",
                        CN     = "https://gitcode.com/xlings-res/libxkbcommon/releases/download/1.7.0/libxkbcommon-1.7.0-linux-aarch64.tar.gz",
                    },
                    sha256 = "034f6cfb55db13fa9d9bf451115cfb8361ab37809693d1a5e5d49e3c95538dfa",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.system")
import("xim.libxpkg.xvm")
import("xim.pkgindex.sysroot")
import("xim.pkgindex.selfcontain")

function install()
    local dir = pkginfo.install_dir()
    os.tryrm(dir)
    os.mv("libxkbcommon-1.7.0", dir)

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
