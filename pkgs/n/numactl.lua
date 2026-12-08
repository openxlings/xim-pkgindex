package = {
    spec = "2",
    homepage = "https://github.com/numactl/numactl",
    name = "numactl",
    description = "NUMA policy library (libnuma.so.1) for Linux",
    maintainers = {"The numactl authors"},
    licenses = {"LGPL-2.1", "GPL-2.0"},
    repo = "https://github.com/numactl/numactl",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"library", "system"},
    keywords = {"numactl", "numa", "libnuma", "lib"},
    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/xlings-res/numactl/releases",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            aarch64 = "https://github.com/xlings-res/numactl/releases/download/${version}/numactl-${version}-linux-aarch64.tar.gz",
                            x86_64 = "https://github.com/xlings-res/numactl/releases/download/${version}/numactl-${version}-linux-x86_64.tar.gz",
                        },
                    },
                    required = true,
                },
                CN = {
                    url = {
                        linux = {
                            aarch64 = "https://gitcode.com/xlings-res-4/numactl/releases/download/${version}/numactl-${version}-linux-aarch64.tar.gz",
                            x86_64 = "https://gitcode.com/xlings-res-4/numactl/releases/download/${version}/numactl-${version}-linux-x86_64.tar.gz",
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
    -- Built by the resource factory (tools/res/build.sh numactl) from upstream's
    -- release tarball, on glibc, in a pinned Debian container: libnuma.so.1, its
    -- headers and numa.pc. The payload needs libc.so.6 and nothing else; the
    -- numactl programs are not part of it. It is here for the database runtimes
    -- that load libnuma.so.1 (mysql).
            deps = { "xim:glibc" },
            -- elfpatch reads this from each dependency and writes the consumer's
            -- RPATH, which is what lets a consumer find the library without
            -- anyone setting LD_LIBRARY_PATH.
            exports = {
                runtime = { libdirs = { "lib" } },
            },
            ["latest"] = { ref = "2.0.19" },
            ["2.0.19"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/numactl/releases/download/2.0.19/numactl-2.0.19-linux-x86_64.tar.gz",
                        CN     = "https://gitcode.com/xlings-res-4/numactl/releases/download/2.0.19/numactl-2.0.19-linux-x86_64.tar.gz",
                    },
                    sha256 = "62d4aa4937b98299c7f4c1588e41a2cb8cb1a8ca166db92072aea03f8e09b8ee",
                },
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/numactl/releases/download/2.0.19/numactl-2.0.19-linux-aarch64.tar.gz",
                        CN     = "https://gitcode.com/xlings-res-4/numactl/releases/download/2.0.19/numactl-2.0.19-linux-aarch64.tar.gz",
                    },
                    sha256 = "02333f8639ab4b7b5ecb866f22b1ae69894e4b5457101959eac1dd4952ae5eb6",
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
    sysroot.relocate_pkgconfig(pkginfo.install_dir(), "lib/pkgconfig")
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
