package = {
    spec = "3",
    homepage = "https://www.pcre.org",
    name = "pcre2",
    description = "Perl Compatible Regular Expressions (v2)",
    maintainers = {"Philip Hazel"},
    licenses = {"BSD-3-Clause"},
    repo = "https://github.com/PCRE2Project/pcre2",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"library", "regex"},
    keywords = {"pcre2", "regex", "lib"},
    xvm_enable = true,


    extensions = {
        autoupdate = {
            source = "https://github.com/xlings-res/pcre2/releases",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            x86_64 = "https://github.com/xlings-res/pcre2/releases/download/${version}/pcre2-${version}-linux-x86_64.tar.gz",
                            aarch64 = "https://github.com/xlings-res/pcre2/releases/download/${version}/pcre2-${version}-linux-aarch64.tar.gz",
                        },
                    },
                    required = true,
                },
                CN = {
                    url = {
                        linux = {
                            x86_64 = "https://gitcode.com/xlings-res/pcre2/releases/download/${version}/pcre2-${version}-linux-x86_64.tar.gz",
                            aarch64 = "https://gitcode.com/xlings-res/pcre2/releases/download/${version}/pcre2-${version}-linux-aarch64.tar.gz",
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
            ["latest"] = { ref = "10.42" },
            ["10.42"] = {

                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/pcre2/releases/download/10.42/pcre2-10.42-linux-x86_64.tar.gz",
                        CN     = "https://gitcode.com/xlings-res/pcre2/releases/download/10.42/pcre2-10.42-linux-x86_64.tar.gz",
                    },
                    sha256 = "aba6cf9ee68d23fab2c0198599cf9fce19927bf986b71309c1ce320fb0d0ff1e",
                },
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/pcre2/releases/download/10.42/pcre2-10.42-linux-aarch64.tar.gz",
                        CN     = "https://gitcode.com/xlings-res/pcre2/releases/download/10.42/pcre2-10.42-linux-aarch64.tar.gz",
                    },
                    sha256 = "0a57dd3732defcd6e434c0580969ccff43a8124aa68e00e48f46ea5fe220b9c1",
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

local libs = { "libpcre2-8.so", "libpcre2-8.so.0" }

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
    system.exec(string.format("sh -c 'rm -f \"%s\"/usr/include/pcre2.h \"%s\"/usr/lib/pkgconfig/libpcre2-8.pc'", sysroot, sysroot))
    return true
end
