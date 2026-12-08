package = {
    spec = "3",
    homepage = "https://curl.se",
    name = "libcurl",
    description = "Multiprotocol file transfer library (libcurl.so.4), shared; xim:curl stays the static CLI",
    maintainers = {"The curl project"},
    licenses = {"curl"},
    repo = "https://github.com/curl/curl",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"library", "network"},
    keywords = {"curl", "libcurl", "http", "lib"},
    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/xlings-res/libcurl/releases",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            aarch64 = "https://github.com/xlings-res/libcurl/releases/download/${version}/libcurl-${version}-linux-aarch64.tar.gz",
                            x86_64 = "https://github.com/xlings-res/libcurl/releases/download/${version}/libcurl-${version}-linux-x86_64.tar.gz",
                        },
                    },
                    required = true,
                },
                CN = {
                    url = {
                        linux = {
                            aarch64 = "https://gitcode.com/xlings-res-1/libcurl/releases/download/${version}/libcurl-${version}-linux-aarch64.tar.gz",
                            x86_64 = "https://gitcode.com/xlings-res-1/libcurl/releases/download/${version}/libcurl-${version}-linux-x86_64.tar.gz",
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
    -- Built by the resource factory (tools/res/build.sh libcurl) from upstream's
    -- release tarball, on glibc, in a pinned Debian container: libcurl.so.4 with
    -- OpenSSL and zlib, its headers and libcurl.pc. What it loads besides libc is
    -- libssl.so.3, libcrypto.so.3 and libz.so.1, which xim:openssl and xim:zlib
    -- provide (declared below); nothing else (no nghttp2, brotli, zstd, libidn2,
    -- libpsl or ssh). The CA bundle path is the system's own and curl's fallback.
            deps = { "xim:glibc", "xim:openssl@3.1.5", "xim:zlib@1.3.1" },
            -- elfpatch reads this from each dependency and writes the consumer's
            -- RPATH, which is what lets a consumer find the library without
            -- anyone setting LD_LIBRARY_PATH.
            exports = {
                runtime = { libdirs = { "lib" } },
            },
            ["latest"] = { ref = "8.23.0" },
            ["8.23.0"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/libcurl/releases/download/8.23.0/libcurl-8.23.0-linux-x86_64.tar.gz",
                        CN     = "https://gitcode.com/xlings-res-1/libcurl/releases/download/8.23.0/libcurl-8.23.0-linux-x86_64.tar.gz",
                    },
                    sha256 = "7dfc5fa66164eba71896d4491236ff7ad91691975d17ab60db2d5964c349490c",
                },
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/libcurl/releases/download/8.23.0/libcurl-8.23.0-linux-aarch64.tar.gz",
                        CN     = "https://gitcode.com/xlings-res-1/libcurl/releases/download/8.23.0/libcurl-8.23.0-linux-aarch64.tar.gz",
                    },
                    sha256 = "761ee7db54ad044fdb6e20a2735f0de50f9cda55af8352fd41dd5141285fb28d",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.system")
import("xim.libxpkg.xvm")
import("xim.libxpkg.path")
import("xim.libxpkg.fs")
import("xim.pkgindex.sysroot")
import("xim.pkgindex.selfcontain")

function install()
    -- Stamp this payload's own dependency closure onto its libraries, so they
    -- resolve from our payloads and not from the host's ld.so.cache.
    selfcontain.seal(pkginfo.install_dir())
    sysroot.relocate_pkgconfig(pkginfo.install_dir(), "lib/pkgconfig")

    -- libcurl.pc says `Requires.private: zlib,openssl`. xim:zlib puts its zlib.pc
    -- on the subos search path; xim:openssl does not (its .pc files sit in
    -- lib64/pkgconfig and are not declared), so `pkg-config --cflags libcurl`
    -- fails on "Package 'openssl' not found" -- pkg-config reads the private
    -- requirements for --cflags too. The link line already names -lssl -lcrypto
    -- in Libs.private, and a consumer of the shared libcurl.so needs neither,
    -- so the one unresolvable requirement is dropped.
    local pc = path.join(pkginfo.install_dir(), "lib", "pkgconfig", "libcurl.pc")
    local content = fs.read(pc)
    if content then
        local fixed = content:gsub("(Requires%.private:[^\n]-)%f[%w]openssl%f[^%w],?", "%1")
        fixed = fixed:gsub("(Requires%.private:[^\n]-),%s*\n", "%1\n")
        if fixed ~= content then fs.write(pc, fixed) end
    end
    return true
end

function config()
    local idir = pkginfo.install_dir()
    local binding = package.name .. "@" .. pkginfo.version()

    xvm.add(package.name)

    sysroot.declare_libs(idir, "lib", binding, pkginfo.version())

    -- Headers into the subos sysroot, so a compiler in this subos can build
    -- against this package, not only run it. Declared rather than copied, so
    -- xlings removes them with the package.
    if not sysroot.declare_headers_tree(idir, "include", "usr/include", binding) then
        sysroot.install_headers_tree(
            path.join(idir, "include"),
            path.join(system.subos_sysrootdir(), "usr", "include"))
    end
    sysroot.declare_pkgconfig(idir, "lib/pkgconfig", binding)
    return true
end

function uninstall()
    xvm.remove(package.name)
    return true
end
