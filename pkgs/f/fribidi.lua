package = {
    spec = "3",
    homepage = "https://github.com/fribidi/fribidi",
    name = "fribidi",
    description = "Free Implementation of the Unicode Bidirectional Algorithm",
    maintainers = {"The FriBidi Developers"},
    licenses = {"LGPL-2.1"},
    repo = "https://github.com/fribidi/fribidi",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"library", "text", "unicode"},
    keywords = {"fribidi", "bidi", "unicode", "lib"},
    xvm_enable = true,


    extensions = {
        autoupdate = {
            source = "https://github.com/xlings-res/fribidi/releases",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            x86_64 = "https://github.com/xlings-res/fribidi/releases/download/${version}/fribidi-${version}-linux-x86_64.tar.gz",
                            aarch64 = "https://github.com/xlings-res/fribidi/releases/download/${version}/fribidi-${version}-linux-aarch64.tar.gz",
                        },
                    },
                    required = true,
                },
                CN = {
                    url = {
                        linux = {
                            x86_64 = "https://gitcode.com/xlings-res/fribidi/releases/download/${version}/fribidi-${version}-linux-x86_64.tar.gz",
                            aarch64 = "https://gitcode.com/xlings-res/fribidi/releases/download/${version}/fribidi-${version}-linux-aarch64.tar.gz",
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
            ["latest"] = { ref = "1.0.13" },
            ["1.0.13"] = {

                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/fribidi/releases/download/1.0.13/fribidi-1.0.13-linux-x86_64.tar.gz",
                        CN     = "https://gitcode.com/xlings-res/fribidi/releases/download/1.0.13/fribidi-1.0.13-linux-x86_64.tar.gz",
                    },
                    sha256 = "c502b6094d11edba64f7d907457eb1e28747fa8ff0fb251bf3b8e0b4c53d49cc",
                },
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/fribidi/releases/download/1.0.13/fribidi-1.0.13-linux-aarch64.tar.gz",
                        CN     = "https://gitcode.com/xlings-res/fribidi/releases/download/1.0.13/fribidi-1.0.13-linux-aarch64.tar.gz",
                    },
                    sha256 = "cc9043ee6be169f5877caf0e3ab1cfb8c8afa74c0970c252f6c2faddbf88e274",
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

local libs = { "libfribidi.so", "libfribidi.so.0" }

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
    local sys_inc = path.join(sysroot, "usr/include")
    fs.mkdir(sys_inc)
    system.exec(string.format("sh -c 'cp -a \"%s\"/include/* \"%s\"/ 2>/dev/null || true'", idir, sys_inc))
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
    system.exec(string.format("sh -c 'rm -rf \"%s\"/usr/include/fribidi; rm -f \"%s\"/usr/lib/pkgconfig/fribidi.pc'", sysroot, sysroot))
    return true
end
