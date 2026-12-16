package = {
    spec = "3",

    homepage = "https://gcc.gnu.org",
    name = "gcc-runtime",
    description = "GCC runtime libraries (libstdc++, libgcc_s, libgomp, libatomic, libitm, libquadmath, libssp) — required by virtually every C++ binary on Linux, including Clang-built ones",

    authors = {"GNU"},
    licenses = {"GPL-3.0-with-GCC-exception", "LGPL-2.1+"},
    repo = "https://gcc.gnu.org/git/?p=gcc.git",
    docs = "https://gcc.gnu.org/onlinedocs/libstdc++/",

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"libc++", "runtime", "lib"},
    keywords = {"libstdc++", "libgcc", "gcc-runtime", "cxx-runtime"},

    -- Pure runtime library bundle: no executables to shim, so no
    -- `programs` and no `xvm_enable`. Consumers (ninja, cmake, node, ...)
    -- pick up the lib64 dir via xlings predicate-driven elfpatch — see
    -- `exports.runtime.libdirs` below.
    --
    -- Why a separate package instead of leaving callers depending on
    -- xim:gcc:
    --   * xim:gcc is the full compiler (~1.1 GB)
    --   * The runtime libs are ~25 MB
    --   * Tools that only need to *run* C++ binaries (ninja, cmake,
    --     node, mdbook, fd, ...) don't need cc1/cc1plus/headers/*.a
    --   * libstdc++ is forward-compatible; one gcc-runtime version
    --     covers every binary built against an equal-or-older GCC

    extensions = {
        autoupdate = {
            source = "https://github.com/xlings-res/gcc-runtime/releases",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            aarch64 = "https://github.com/xlings-res/gcc-runtime/releases/download/${version}/gcc-runtime-${version}-linux-aarch64.tar.gz",
                            x86_64 = "https://github.com/xlings-res/gcc-runtime/releases/download/${version}/gcc-runtime-${version}-linux-x86_64.tar.gz",
                        },
                    },
                    required = true,
                },
                CN = {
                    url = {
                        linux = {
                            aarch64 = "https://gitcode.com/xlings-res/gcc-runtime/releases/download/${version}/gcc-runtime-${version}-linux-aarch64.tar.gz",
                            x86_64 = "https://gitcode.com/xlings-res/gcc-runtime/releases/download/${version}/gcc-runtime-${version}-linux-x86_64.tar.gz",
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
            -- Tracks GCC main version. libstdc++ ABI is forward-
            -- compatible (versioned symbols GLIBCXX_3.4.x), so a single
            -- modern gcc-runtime covers all consumers.
            ["latest"] = { ref = "16.1.0" },
            -- 16.1.0: GLIBCXX_3.4.35, what a program built by the index's gcc 16.1.0 needs (a
            -- std::jthread's stop token, an atomic wait); extracted from gcc 16.1.0-r1.
            ["16.1.0"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/gcc-runtime/releases/download/16.1.0/gcc-runtime-16.1.0-linux-x86_64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/gcc-runtime/releases/download/16.1.0/gcc-runtime-16.1.0-linux-x86_64.tar.gz",
                    },
                    sha256 = "5f0fbaebcf528a434c45fcfdbcb2713c7b279563c53dfe054d5bcd4544a701aa",
                },
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/gcc-runtime/releases/download/16.1.0/gcc-runtime-16.1.0-linux-aarch64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/gcc-runtime/releases/download/16.1.0/gcc-runtime-16.1.0-linux-aarch64.tar.gz",
                    },
                    sha256 = "eb119064117c7cf5337da5104a85f5f57add047cc5d86e1aa36083fb7b907be0",
                },
            },
            ["15.1.0"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/gcc-runtime/releases/download/15.1.0/gcc-runtime-15.1.0-linux-x86_64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/gcc-runtime/releases/download/15.1.0/gcc-runtime-15.1.0-linux-x86_64.tar.gz",
                    },
                    sha256 = "4ec5c74bc73bc42540ac3c39124e403613be5c9aaa93c036bd938d32884495a5",
                },
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/gcc-runtime/releases/download/15.1.0/gcc-runtime-15.1.0-linux-aarch64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/gcc-runtime/releases/download/15.1.0/gcc-runtime-15.1.0-linux-aarch64.tar.gz",
                    },
                    sha256 = "86aed3a2f78f623c48fa0dffa0eb377d405343ee5c733ee96f38f598e87d8b6e",
                },
            },

            deps = {
                runtime = { "xim:glibc@>=2.39" },
                build = { "xim:patchelf@0.18.0" },
            },
            exports = {
                runtime = {
                    -- xlings install-time elfpatch reads this and
                    -- appends `<install_dir>/lib64` to consumers' RPATH
                    -- so libstdc++.so.6 / libgcc_s.so.1 / ... resolve
                    -- without the consumer hardcoding paths. Per the
                    -- libxpkg ExportsRuntime schema (xpkg.cppm), the
                    -- field for lib search dirs is `libdirs` (string
                    -- list). `abi` is reserved for a single-string ABI
                    -- disambiguation tag (e.g. "linux-x86_64-glibc"),
                    -- only meaningful when multiple libc providers
                    -- coexist — gcc-runtime doesn't need it.
                    libdirs = { "lib64" },
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.selfcontain")

function install()
    -- Tarball extracts to gcc-runtime-<ver>-linux-x86_64/lib64/. Move
    -- the whole tree to install_dir as-is; the .so RPATHs were stripped
    -- at build time, so the consumer's RPATH (set by elfpatch via
    -- exports.runtime.libdirs) is what ld.so uses to resolve transitive
    -- deps (libc/libm via xim:glibc).

    -- Stamp this payload's own dependency closure onto its libraries, so they
    -- resolve from our payloads and not from the host's ld.so.cache.
    selfcontain.seal(pkginfo.install_dir())
    return true
end

function config()
    xvm.add(package.name)
    return true
end

function uninstall()
    return true
end
