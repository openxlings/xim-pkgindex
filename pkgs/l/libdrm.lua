package = {
    spec = "2",

    homepage = "https://dri.freedesktop.org/",
    name = "libdrm",
    description = "Userspace interface to the kernel DRM services",

    authors = {"Mesa contributors"},
    licenses = {"MIT"},
    repo = "https://gitlab.freedesktop.org/mesa/drm",

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"graphics", "lib"},
    keywords = {"libdrm", "graphics", "gl"},

    extensions = {
        autoupdate = {
            source = "https://github.com/xlings-res/libdrm/releases",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            aarch64 = "https://github.com/xlings-res/libdrm/releases/download/${version}/libdrm-${version}-linux-aarch64.tar.gz",
                            x86_64 = "https://github.com/xlings-res/libdrm/releases/download/${version}/libdrm-${version}-linux-x86_64.tar.gz",
                        },
                    },
                    required = true,
                },
                CN = {
                    url = {
                        linux = {
                            aarch64 = "https://gitcode.com/xlings-res/libdrm/releases/download/${version}/libdrm-${version}-linux-aarch64.tar.gz",
                            x86_64 = "https://gitcode.com/xlings-res/libdrm/releases/download/${version}/libdrm-${version}-linux-x86_64.tar.gz",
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
            deps = { "xim:libpciaccess@>=0.18", "xim:glibc" },
            -- elfpatch reads this from each dependency and writes the consumer's
            -- RPATH, which is what makes the stack resolve without anyone
            -- setting LD_LIBRARY_PATH. Same mechanism `gcc-runtime` uses.
            exports = {
                runtime = { libdirs = { "lib" } },
            },
            ["latest"] = { ref = "2.4.134" },
            ["2.4.134"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/libdrm/releases/download/2.4.134/libdrm-2.4.134-linux-x86_64.tar.gz",
                        CN     = "https://gitcode.com/xlings-res/libdrm/releases/download/2.4.134/libdrm-2.4.134-linux-x86_64.tar.gz",
                    },
                    sha256 = "deffeeb36e76afde007bf07dd95c9371b93bc4884d89519449294f5f1913276f",
                },
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/libdrm/releases/download/2.4.134/libdrm-2.4.134-linux-aarch64.tar.gz",
                        CN     = "https://gitcode.com/xlings-res/libdrm/releases/download/2.4.134/libdrm-2.4.134-linux-aarch64.tar.gz",
                    },
                    sha256 = "b57fe906f22630cefb41c96ae5b5f153c21226ce2da39f6212fd44e82fc8562e",
                },
            },
            ["2.4.123"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/libdrm/releases/download/2.4.123/libdrm-2.4.123-linux-x86_64.tar.gz",
                        CN     = "https://gitcode.com/xlings-res/libdrm/releases/download/2.4.123/libdrm-2.4.123-linux-x86_64.tar.gz",
                    },
                    sha256 = "8f70c903b3cd593c6b42f9621aacff2c6f6dcd96732cc91e5aad4a00357c53c1",
                },
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/libdrm/releases/download/2.4.123/libdrm-2.4.123-linux-aarch64.tar.gz",
                        CN     = "https://gitcode.com/xlings-res/libdrm/releases/download/2.4.123/libdrm-2.4.123-linux-aarch64.tar.gz",
                    },
                    sha256 = "9924500b269cc9038de82bee04118ec494e8c3e1d9a951b840e605ae173b326e",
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
    os.mv("libdrm-" .. pkginfo.version(), dir)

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
