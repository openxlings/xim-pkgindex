package = {
    spec = "3",
    homepage = "https://clang.llvm.org/extra/",

    name = "llvm-tools",
    description = "LLVM development tools (clang-format, clang-tidy, clangd)",
    maintainers = {"LLVM Project"},
    licenses = {"Apache-2.0 WITH LLVM-exception"},
    repo = "https://github.com/llvm/llvm-project",

    type = "package",
    archs = {"x86_64", "arm64", "aarch64"},
    status = "stable",
    categories = {"toolchain", "llvm", "formatter", "linter"},
    keywords = {"clang-format", "clang-tidy", "clangd", "llvm", "lsp"},

    xvm_enable = true,



    extensions = {
        autoupdate = {
            source = "https://github.com/xlings-res/llvm/releases",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            aarch64 = "https://github.com/xlings-res/llvm/releases/download/${version}/llvm-tools-${version}-linux-aarch64.tar.gz",
                            x86_64 = "https://github.com/xlings-res/llvm/releases/download/${version}/llvm-tools-${version}-linux-x86_64.tar.gz",
                        },
                        windows = "https://github.com/xlings-res/llvm/releases/download/${version}/llvm-tools-${version}-windows-x86_64.zip",
                        macosx = "https://github.com/xlings-res/llvm/releases/download/${version}/llvm-tools-${version}-macosx-arm64.tar.xz",
                    },
                    required = true,
                },
                CN = {
                    url = {
                        linux = {
                            aarch64 = "https://gitcode.com/xlings-res/llvm/releases/download/${version}/llvm-tools-${version}-linux-aarch64.tar.gz",
                            x86_64 = "https://gitcode.com/xlings-res/llvm/releases/download/${version}/llvm-tools-${version}-linux-x86_64.tar.gz",
                        },
                        windows = "https://gitcode.com/xlings-res/llvm/releases/download/${version}/llvm-tools-${version}-windows-x86_64.zip",
                        macosx = "https://gitcode.com/xlings-res/llvm/releases/download/${version}/llvm-tools-${version}-macosx-arm64.tar.xz",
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
            -- These three are the payload's ENTIRE external closure, measured
            -- rather than guessed: every bin/ ELF here needs exactly
            -- libm/libc/ld-linux (glibc), libstdc++/libgcc_s (gcc-runtime) and
            -- libz (zlib), and lib/ holds only clang's header tree, no
            -- libraries at all.
            --
            -- Declaring glibc is also what switches the interpreter. elfpatch's
            -- predicate fires when a runtime dep exports `runtime.loader`, which
            -- glibc does; xlings then rewrites PT_INTERP and sets RPATH to the
            -- dependency closure at install time. Without the declaration the
            -- payload keeps upstream's INTERP, the HOST's ld-linux.
            --
            -- The other two are not optional extras once the interpreter moves.
            -- Our loader's compiled-in cache path is the build machine's
            -- (`/home/xlings/.xlings_data/.../etc/ld.so.cache`) and exists
            -- nowhere, so after the switch there is NO host fallback: a library
            -- absent from the closure is not found, full stop. Declaring only
            -- glibc here would leave libstdc++ and libz unresolvable and the
            -- tools would not start.
            deps = { "xim:glibc", "xim:gcc-runtime", "xim:zlib" },
            ["latest"] = { ref = "23.1.3" },
            ["20.1.7"] = {
                -- 1: an install hook, so clients up to 2026.12.5.3 relocate it (elfpatch).
                revision = 1,
                floor = 1,
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/llvm/releases/download/20.1.7/llvm-tools-20.1.7-linux-x86_64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/llvm/releases/download/20.1.7/llvm-tools-20.1.7-linux-x86_64.tar.gz",
                    },
                    sha256 = nil,
                },
            },
            ["22.1.8"] = {
                -- 1: an install hook, so clients up to 2026.12.5.3 relocate it (elfpatch).
                revision = 1,
                floor = 1,
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/llvm/releases/download/22.1.8/llvm-tools-22.1.8-linux-x86_64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/llvm/releases/download/22.1.8/llvm-tools-22.1.8-linux-x86_64.tar.gz",
                    },
                    sha256 = nil,
                },
            },
            ["23.1.3"] = {
                -- 1: an install hook, so clients up to 2026.12.5.3 relocate it (elfpatch).
                revision = 1,
                floor = 1,
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/llvm/releases/download/23.1.3/llvm-tools-23.1.3-linux-x86_64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/llvm/releases/download/23.1.3/llvm-tools-23.1.3-linux-x86_64.tar.gz",
                    },
                    sha256 = "6c03abca4dff4e12368ed0ce17ec32efdefd92ca7083a3aaa12c113682cb6026",
                },
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/llvm/releases/download/23.1.3/llvm-tools-23.1.3-linux-aarch64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/llvm/releases/download/23.1.3/llvm-tools-23.1.3-linux-aarch64.tar.gz",
                    },
                    sha256 = "e9c3675a170d6f1aaa21ee2fd9c8ba7c67813aab4721d87772f45a83c0c89ad2",
                },
            },
        },
        windows = {
            strip = 1,
            ["latest"] = { ref = "23.1.3" },
            ["20.1.7"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/llvm/releases/download/20.1.7/llvm-tools-20.1.7-windows-x86_64.zip",
                    CN = "https://gitcode.com/xlings-res/llvm/releases/download/20.1.7/llvm-tools-20.1.7-windows-x86_64.zip",
                },
                sha256 = nil,
            },
            ["22.1.8"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/llvm/releases/download/22.1.8/llvm-tools-22.1.8-windows-x86_64.zip",
                    CN = "https://gitcode.com/xlings-res/llvm/releases/download/22.1.8/llvm-tools-22.1.8-windows-x86_64.zip",
                },
                sha256 = nil,
            },
            ["23.1.3"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/llvm/releases/download/23.1.3/llvm-tools-23.1.3-windows-x86_64.zip",
                    CN = "https://gitcode.com/xlings-res/llvm/releases/download/23.1.3/llvm-tools-23.1.3-windows-x86_64.zip",
                },
                sha256 = "a17a959e3df3fb00336f6f752a13b392a914e838b8bd93c22036c792ec2426df",
            },
        },
        -- Apple Silicon only, mirroring llvm.lua's macosx (which ships
        -- macOS-ARM64). The slim bundle is carved from the upstream full
        -- LLVM release via .agents/tools/build-llvm-tools.sh; clang-format,
        -- clang-tidy and clangd are self-contained (system-only dylibs).
        -- The bundle also ships lib/clang/<major>/include (clang builtin
        -- headers) so clangd's derived resource-dir resolves stddef.h etc.
        -- for files that include libc++ headers (e.g. #include <gtest/gtest.h>).
        macosx = {
            strip = 1,
            ["latest"] = { ref = "23.1.3" },
            ["20.1.7"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/llvm/releases/download/20.1.7/llvm-tools-20.1.7-macosx-arm64.tar.xz",
                    CN = "https://gitcode.com/xlings-res/llvm/releases/download/20.1.7/llvm-tools-20.1.7-macosx-arm64.tar.xz",
                },
                sha256 = nil,
            },
            ["22.1.8"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/llvm/releases/download/22.1.8/llvm-tools-22.1.8-macosx-arm64.tar.xz",
                    CN = "https://gitcode.com/xlings-res/llvm/releases/download/22.1.8/llvm-tools-22.1.8-macosx-arm64.tar.xz",
                },
                sha256 = nil,
            },
            ["23.1.3"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/llvm/releases/download/23.1.3/llvm-tools-23.1.3-macosx-arm64.tar.xz",
                    CN = "https://gitcode.com/xlings-res/llvm/releases/download/23.1.3/llvm-tools-23.1.3-macosx-arm64.tar.xz",
                },
                sha256 = "a66806a1d80e7088ea3ca9665ad021f64946138049a8b86937a15d6d2c39fb08",
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.libxpkg.log")
import("xim.libxpkg.fs")
import("xim.libxpkg.path")

local tools = { "clang-format", "clang-tidy", "clangd" }


-- The payload is in place when install() starts (spec 3); this hook adjusts
-- nothing. It is here for the clients up to 2026.12.5.3, which relocate a
-- payload (elfpatch) only after an install hook ran: without one, the
-- program kept the build machine's loader. Remove it when the index's oldest
-- client relocates a package that has no install hook.
function install()
    return true
end

function config()
    local bindir = path.join(pkginfo.install_dir(), "bin")
    local binding = package.name .. "@" .. pkginfo.version()

    xvm.add(package.name)

    for _, tool in ipairs(tools) do
        local filename = tool
        if pkginfo.platform() == "windows" then
            filename = tool .. ".exe"
        end
        if fs.is_file(path.join(bindir, filename)) then
            xvm.add(tool, {
                bindir = bindir,
                binding = binding,
            })
        end
    end

    return true
end

function uninstall()
    xvm.remove(package.name)

    for _, tool in ipairs(tools) do
        xvm.remove(tool)
    end

    return true
end
