-- arm-mingw-gcc: Arm's GNU toolchain for Windows on Arm64 -- GCC, binutils and MinGW-w64 for
-- aarch64-w64-mingw32, the toolchain that runs on Windows on ARM64 itself
-- (github.com/arm/gnu-toolchain-for-windows-on-arm64). Arm publishes a weekly pre-release built
-- from the upstream projects' commits of that week; the version here is GCC's with the
-- snapshot's date (17.0.0-20261219 is the release v2026.12.19, whose notes name the binutils,
-- GCC and MinGW-w64 commits).
--
-- Mirrored at xlings-res/arm-mingw-gcc (GLOBAL github, CN gitcode xlings-res-1) by
-- `tools/res/build.sh arm-mingw-gcc`: Arm's archive keeps its tree at the root, and is given the
-- top directory arm-mingw-gcc-<version>-windows-aarch64/, every entry's compressed bytes
-- unchanged (README.provenance inside names the input and its digest). The admission record is
-- .agents/docs/2026-12-20-arm-mingw-gcc-windows-aarch64-resource-admission.json.
--
-- Self-contained: its own binutils, MinGW-w64 CRT (UCRT) and libstdc++. Configured with
-- --enable-version-specific-runtime-libs: the C++ headers and bits/std.cc are under
-- lib/gcc/aarch64-w64-mingw32/<gcc>/include/c++/, named by libstdc++.modules.json beside the
-- libraries (`g++ -print-file-name=libstdc++.modules.json`), so `import std` works. Exceptions
-- are SJLJ: GCC's aarch64 MinGW target has no SEH unwinding yet. std::print's Windows console
-- functions are in libstdc++exp (-lstdc++exp). Measured on windows-11-arm: import std, named
-- modules and an exception thrown across modules, linked -static, run.
--
-- Not the release's cross toolchains for Linux and macOS arm64: their programs need the host's
-- libraries (Linux: glibc 2.38, libz and libzstd; macOS: Homebrew's libzstd at /opt/homebrew).
--
-- mcpp names it for `gcc` on aarch64-windows-gnu (its `mingw-gcc-aarch64` provider).
package = {
    spec = "3",
    homepage = "https://github.com/arm/gnu-toolchain-for-windows-on-arm64",
    name = "arm-mingw-gcc",
    description = "Arm's GNU toolchain for Windows on Arm64: GCC, binutils and MinGW-w64 for aarch64-w64-mingw32",
    maintainers = {"Arm"},
    licenses = {"GPL-3.0-or-later", "GPL-3.0-or-later WITH GCC-exception-3.1"},
    repo = "https://github.com/arm/gnu-toolchain-for-windows-on-arm64",
    type = "package",
    archs = {"aarch64"},
    status = "dev",
    categories = {"compiler", "toolchain", "gcc", "mingw"},
    keywords = {"gcc", "g++", "mingw", "mingw-w64", "windows", "arm64", "aarch64", "woa", "compiler"},
    xvm_enable = true,
    -- The target-prefixed programs: the unprefixed gcc and g++ of this payload stay its own, so
    -- they never shadow another provider's on the same machine.
    programs = {
        "aarch64-w64-mingw32-gcc", "aarch64-w64-mingw32-g++", "aarch64-w64-mingw32-c++",
        "aarch64-w64-mingw32-gcc-ar", "aarch64-w64-mingw32-gcc-nm", "aarch64-w64-mingw32-gcc-ranlib",
        "aarch64-w64-mingw32-gfortran",
    },

    extensions = {
        autoupdate = {
            source = "https://github.com/xlings-res/arm-mingw-gcc/releases",
            resources = {
                GLOBAL = {
                    url = {
                        windows = {
                            aarch64 = "https://github.com/xlings-res/arm-mingw-gcc/releases/download/${version}/arm-mingw-gcc-${version}-windows-aarch64.zip",
                        },
                    },
                    required = true,
                },
                CN = {
                    url = {
                        windows = {
                            aarch64 = "https://gitcode.com/xlings-res-1/arm-mingw-gcc/releases/download/${version}/arm-mingw-gcc-${version}-windows-aarch64.zip",
                        },
                    },
                    required = true,
                },
            },
            verify = "sha256-sidecar",
        },
    },

    xpm = {
        windows = {
            strip = 1,
            ["latest"] = { ref = "17.0.0-20261219" },
            ["17.0.0-20261219"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/arm-mingw-gcc/releases/download/17.0.0-20261219/arm-mingw-gcc-17.0.0-20261219-windows-aarch64.zip",
                        CN     = "https://gitcode.com/xlings-res-1/arm-mingw-gcc/releases/download/17.0.0-20261219/arm-mingw-gcc-17.0.0-20261219-windows-aarch64.zip",
                    },
                    sha256 = "e397f9a80d6e0aca60208769cf84a8d2659a2382acab28fd20a3919ef26cb449",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")

function install()
    return true
end

function config()
    local bindir = path.join(pkginfo.install_dir(), "bin")
    local binding = package.name .. "@" .. pkginfo.version()
    xvm.add(package.name)
    for _, prog in ipairs(package.programs) do
        xvm.add(prog, { bindir = bindir, binding = binding })
    end
    return true
end

function uninstall()
    xvm.remove(package.name)
    for _, prog in ipairs(package.programs) do
        xvm.remove(prog)
    end
    return true
end
