package = {
    spec = "2",

    homepage = "https://www.x.org",
    name = "libxshmfence",
    description = "Shared-memory fences for DRI3",

    authors = {"X.Org Foundation"},
    licenses = {"MIT"},
    repo = "https://gitlab.freedesktop.org/xorg/lib/libxshmfence",

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"graphics", "lib"},
    keywords = {"libxshmfence", "graphics", "x11"},

    extensions = {
        autoupdate = {
            source = "https://github.com/xlings-res/libxshmfence/releases",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            aarch64 = "https://github.com/xlings-res/libxshmfence/releases/download/${version}/libxshmfence-${version}-linux-aarch64.tar.gz",
                            x86_64 = "https://github.com/xlings-res/libxshmfence/releases/download/${version}/libxshmfence-${version}-linux-x86_64.tar.gz",
                        },
                    },
                    required = true,
                },
                CN = {
                    url = {
                        linux = {
                            aarch64 = "https://gitcode.com/xlings-res/libxshmfence/releases/download/${version}/libxshmfence-${version}-linux-aarch64.tar.gz",
                            x86_64 = "https://gitcode.com/xlings-res/libxshmfence/releases/download/${version}/libxshmfence-${version}-linux-x86_64.tar.gz",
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
            -- libxshmfence.so.1 names libc.so.6 itself (DT_NEEDED); a consumer
            -- declaring glibc does not put it in this payload's RPATH.
            deps = { "xim:glibc" },
            -- elfpatch reads this from each dependency and writes the consumer's
            -- RPATH, which is what makes the stack resolve without anyone
            -- setting LD_LIBRARY_PATH. Same mechanism `gcc-runtime` uses.
            exports = {
                runtime = { libdirs = { "lib" } },
            },
            ["latest"] = { ref = "1.3.2" },
            ["1.3.2"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/libxshmfence/releases/download/1.3.2/libxshmfence-1.3.2-linux-x86_64.tar.gz",
                        CN     = "https://gitcode.com/xlings-res/libxshmfence/releases/download/1.3.2/libxshmfence-1.3.2-linux-x86_64.tar.gz",
                    },
                    sha256 = "dce29073e3225e2001ecba00b115cfee9062b85ef4e15a454db3b671454fdc9f",
                },
                -- 1.3.2-r1: the first aarch64 build (in the 1.3.2 release)
                -- carried its build's include path in the .pc's Cflags.
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/libxshmfence/releases/download/1.3.2-r1/libxshmfence-1.3.2-r1-linux-aarch64.tar.gz",
                        CN     = "https://gitcode.com/xlings-res/libxshmfence/releases/download/1.3.2-r1/libxshmfence-1.3.2-r1-linux-aarch64.tar.gz",
                    },
                    sha256 = "eb2a488ce33f3b322f91944bc786d61f14b8f5050fc812e68a8166d2f17f2e36",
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
    os.mv("libxshmfence-1.3.2", dir)

    -- Stamp this payload's own dependency closure onto its libraries, so they
    -- resolve from our payloads and not from the host's ld.so.cache.
    selfcontain.seal(pkginfo.install_dir())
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
    return true
end

function uninstall()
    xvm.remove(package.name)
    return true
end
