package = {
    spec = "3",
    homepage = "https://pagure.io/libaio",
    name = "libaio",
    description = "Linux kernel asynchronous I/O access library (libaio.so.1)",
    maintainers = {"The libaio authors"},
    licenses = {"LGPL-2.1"},
    repo = "https://pagure.io/libaio",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"library", "io"},
    keywords = {"libaio", "aio", "async-io", "lib"},
    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/xlings-res/libaio/releases",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            aarch64 = "https://github.com/xlings-res/libaio/releases/download/${version}/libaio-${version}-linux-aarch64.tar.gz",
                            x86_64 = "https://github.com/xlings-res/libaio/releases/download/${version}/libaio-${version}-linux-x86_64.tar.gz",
                        },
                    },
                    required = true,
                },
                CN = {
                    url = {
                        linux = {
                            aarch64 = "https://gitcode.com/xlings-res-2/libaio/releases/download/${version}/libaio-${version}-linux-aarch64.tar.gz",
                            x86_64 = "https://gitcode.com/xlings-res-2/libaio/releases/download/${version}/libaio-${version}-linux-x86_64.tar.gz",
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
    -- Built by the resource factory (tools/res/build.sh libaio) from the
    -- release tarball upstream published (the digest in tools/res/inputs.txt),
    -- on glibc, in a pinned Debian container. The payload needs libc.so.6 and
    -- nothing else; it is here for the database runtimes that load libaio.so.1
    -- (mysql).
            deps = { "xim:glibc" },
            -- elfpatch reads this from each dependency and writes the consumer's
            -- RPATH, which is what lets a consumer find the library without
            -- anyone setting LD_LIBRARY_PATH.
            exports = {
                runtime = { libdirs = { "lib" } },
            },
            ["latest"] = { ref = "0.3.113" },
            ["0.3.113"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/libaio/releases/download/0.3.113/libaio-0.3.113-linux-x86_64.tar.gz",
                        CN     = "https://gitcode.com/xlings-res-2/libaio/releases/download/0.3.113/libaio-0.3.113-linux-x86_64.tar.gz",
                    },
                    sha256 = "50fc080a73439d3bd68aee0ccece18431396303f09e82843952e0d82a09417b0",
                },
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/libaio/releases/download/0.3.113/libaio-0.3.113-linux-aarch64.tar.gz",
                        CN     = "https://gitcode.com/xlings-res-2/libaio/releases/download/0.3.113/libaio-0.3.113-linux-aarch64.tar.gz",
                    },
                    sha256 = "ec8de80b8ead98f77bdd69832940ae22f08666d3a38ffab47264171919808c4c",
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
    -- Stamp this payload's own dependency closure onto its libraries, so they
    -- resolve from our payloads and not from the host's ld.so.cache.
    selfcontain.seal(pkginfo.install_dir())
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
    return true
end

function uninstall()
    xvm.remove(package.name)
    return true
end
