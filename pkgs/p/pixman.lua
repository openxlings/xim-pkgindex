package = {
    spec = "3",
    homepage = "https://pixman.org",

    name = "pixman",
    description = "Low-level pixel manipulation library (cairo backend)",
    maintainers = {"The Pixman Project"},
    licenses = {"MIT"},
    repo = "https://gitlab.freedesktop.org/pixman/pixman",

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"graphics", "library"},
    keywords = {"pixman", "pixel", "graphics", "cairo"},

    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/xlings-res/pixman/releases",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            x86_64 = "https://github.com/xlings-res/pixman/releases/download/${version}/pixman-${version}-linux-x86_64.tar.gz",
                            aarch64 = "https://github.com/xlings-res/pixman/releases/download/${version}/pixman-${version}-linux-aarch64.tar.gz",
                        },
                    },
                    required = true,
                },
                CN = {
                    url = {
                        linux = {
                            x86_64 = "https://gitcode.com/xlings-res/pixman/releases/download/${version}/pixman-${version}-linux-x86_64.tar.gz",
                            aarch64 = "https://gitcode.com/xlings-res/pixman/releases/download/${version}/pixman-${version}-linux-aarch64.tar.gz",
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
            ["latest"] = { ref = "0.42.2" },
            ["0.42.2"] = {

                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/pixman/releases/download/0.42.2/pixman-0.42.2-linux-x86_64.tar.gz",
                        CN     = "https://gitcode.com/xlings-res/pixman/releases/download/0.42.2/pixman-0.42.2-linux-x86_64.tar.gz",
                    },
                    sha256 = "8b721ae3ae5ea1006245b0253684ed29ec5208751e9e6684b6e0abd7f27494cf",
                },
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/pixman/releases/download/0.42.2/pixman-0.42.2-linux-aarch64.tar.gz",
                        CN     = "https://gitcode.com/xlings-res/pixman/releases/download/0.42.2/pixman-0.42.2-linux-aarch64.tar.gz",
                    },
                    sha256 = "eaac5d097ec72685d0aae0f57d12bb9834d4597e57ed090def9c5e599aa1f464",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.system")
import("xim.libxpkg.xvm")
import("xim.libxpkg.fs")
import("xim.libxpkg.path")
import("xim.pkgindex.sysroot")

-- 通用二进制包安装: tarball 内是 <pkg>-<ver>-linux-x86_64/{lib,include,lib/pkgconfig}
local libs = { "libpixman-1.so", "libpixman-1.so.0" }

function install()

    -- The .pc files in this payload say `libdir=${prefix}/lib/x86_64-linux-gnu`
    -- -- a Debian-family build host -- against a payload with a flat lib/.
    -- Rewriting `prefix=` alone (what this recipe did) leaves pkg-config
    -- emitting -L for a directory that does not exist. It still links, because
    -- the subos lib search path covers it, and then the consumer that stamped
    -- its RPATH from `pkg-config --variable=libdir` dies at startup.
    sysroot.relocate_pkgconfig(pkginfo.install_dir(), "lib/pkgconfig")

    return true
end

function config()
    local idir = pkginfo.install_dir()
    local libdir = path.join(idir, "lib")
    local binding = package.name .. "@" .. pkginfo.version()
    xvm.add(package.name)
    for _, lib in ipairs(libs) do
        if fs.is_file(path.join(libdir, lib)) then
            xvm.add(lib, { type = "lib", bindir = libdir, filename = lib, alias = lib, binding = binding })
        end
    end
    local sysroot = system.subos_sysrootdir()
    -- headers → sysroot/usr/include
    local sys_inc = path.join(sysroot, "usr/include")
    fs.mkdir(sys_inc)
    local inc = path.join(idir, "include")
    if fs.is_dir(inc) then
        system.exec(string.format("sh -c 'cp -a \"%s\"/* \"%s\"/ 2>/dev/null || true'", inc, sys_inc))
    end
    -- *.pc → sysroot, prefix 重写到 install dir
    local sys_pc = path.join(sysroot, "usr/lib/pkgconfig")
    fs.mkdir(sys_pc)
    -- The payload's .pc files were already pointed at the payload in
    -- install(); copying them verbatim is what keeps that the only answer.
    system.exec(string.format(
        "sh -c 'for pc in \"%s\"/lib/pkgconfig/*.pc; do [ -f \"$pc\" ] && cp -f \"$pc\" \"%s\"/; done'",
        idir, sys_pc
    ))
    return true
end

function uninstall()
    xvm.remove(package.name)
    for _, lib in ipairs(libs) do xvm.remove(lib) end
    local sysroot = system.subos_sysrootdir()
    fs.remove(path.join(sysroot, "usr/include/pixman-1"))
    system.exec(string.format("sh -c 'rm -f \"%s\"/usr/lib/pkgconfig/pixman-1.pc'", sysroot))
    return true
end
