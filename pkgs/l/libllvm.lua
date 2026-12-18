package = {
    spec = "2",

    homepage = "https://llvm.org",
    -- Platform version sets differ ON PURPOSE: Linux lists 20.1.7 (mesa) and
    -- 23.1.3; macOS has only 23.1.3, the run-time half of the macOS llvm-dev kit.
    -- There is no Windows entry: the Windows kit is static (no shared libLLVM
    -- to be the runtime of; the design records it as not applicable).
    platform_versions_diverge = true,
    name = "libllvm",
    description = "LLVM as a shared library — the code generator mesa's llvmpipe and radeonsi use",

    authors = {"LLVM Project"},
    licenses = {"Apache-2.0 WITH LLVM-exception"},
    repo = "https://github.com/llvm/llvm-project",

    type = "package",
    archs = {"x86_64", "aarch64", "arm64"},
    status = "stable",
    categories = {"graphics", "lib"},
    keywords = {"libllvm", "graphics", "gl"},

    extensions = {


        autoupdate = {
            source = "https://github.com/xlings-res/libllvm/releases",
            divergence = "platform",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            aarch64 = "https://github.com/xlings-res/libllvm/releases/download/${version}/libllvm-${version}-linux-aarch64.tar.gz",
                            x86_64 = "https://github.com/xlings-res/libllvm/releases/download/${version}/libllvm-${version}-linux-x86_64.tar.gz",
                        },
                        macosx = "https://github.com/xlings-res/libllvm/releases/download/${version}/libllvm-${version}-macosx-arm64.tar.gz",
                    },
                    required = true,
                },
                CN = {
                    url = {
                        linux = {
                            aarch64 = "https://gitcode.com/xlings-res/libllvm/releases/download/${version}/libllvm-${version}-linux-aarch64.tar.gz",
                            x86_64 = "https://gitcode.com/xlings-res/libllvm/releases/download/${version}/libllvm-${version}-linux-x86_64.tar.gz",
                        },
                        macosx = "https://gitcode.com/xlings-res/libllvm/releases/download/${version}/libllvm-${version}-macosx-arm64.tar.gz",
                    },
                    required = true,
                },
            },
            verify = "sha256-sidecar",
        },
    },

    xpm = {
        linux = {
            -- The floors are the measured ones of the newest payload (23.1.3,
            -- built by build-llvm-family.sh): libLLVM.so imports cosh/sinh at
            -- GLIBC_2.44, the C++ side is GLIBCXX_3.4.30 / CXXABI_1.3.13 which
            -- gcc-runtime 15.1.0 defines. `deps` is per platform, so 20.1.7
            -- resolves glibc >= 2.44 as well; its asset is untouched and its
            -- one consumer, the mesa build's SubOS, already has glibc 2.44.3.
            deps = { "xim:gcc-runtime@>=15", "xim:glibc@>=2.44" },
            -- elfpatch reads this from each dependency and writes the consumer's
            -- RPATH, which is what makes the stack resolve without anyone
            -- setting LD_LIBRARY_PATH. Same mechanism `gcc-runtime` uses.
            exports = {
                runtime = { libdirs = { "lib" } },
            },
            -- 23.1.3 is the run-time half of the llvm-dev 23.1.3 kit, built
            -- from the same source build (tools/res/graphics/build-llvm-family.sh)
            -- so libLLVM.so.23.1 and its @LLVM_23.1 symbols are the exact pair
            -- of the kit. 20.1.7 stays listed unchanged for mesa.
            ["latest"] = { ref = "23.1.3" },
            ["20.1.7"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/libllvm/releases/download/20.1.7/libllvm-20.1.7-linux-x86_64.tar.gz",
                        CN     = "https://gitcode.com/xlings-res/libllvm/releases/download/20.1.7/libllvm-20.1.7-linux-x86_64.tar.gz",
                    },
                    sha256 = "1de66726fb14ed043e1f6a17ffb80e03578c2e01da85f024c46689140d31246f",
                },
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/libllvm/releases/download/20.1.7/libllvm-20.1.7-linux-aarch64.tar.gz",
                        CN     = "https://gitcode.com/xlings-res/libllvm/releases/download/20.1.7/libllvm-20.1.7-linux-aarch64.tar.gz",
                    },
                    sha256 = "a8d79cb8d1a4ebd75ae4d75850056a2cec6f42f7b447441947ff42b786b96e80",
                },
            },
            ["23.1.3"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/libllvm/releases/download/23.1.3/libllvm-23.1.3-linux-x86_64.tar.gz",
                        CN     = "https://gitcode.com/xlings-res/libllvm/releases/download/23.1.3/libllvm-23.1.3-linux-x86_64.tar.gz",
                    },
                    sha256 = "c182d356dd48c722e93f5e7a02b2b02fbe95ce6ed5945ecfa80d9014426bc73e",
                },
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/libllvm/releases/download/23.1.3/libllvm-23.1.3-linux-aarch64.tar.gz",
                        CN     = "https://gitcode.com/xlings-res/libllvm/releases/download/23.1.3/libllvm-23.1.3-linux-aarch64.tar.gz",
                    },
                    sha256 = "2d7b0ffef63304af950c126510a20e8597ca1dc0f59ed398042fb64d5812a092",
                },
            },
        },

        -- macOS arm64: libLLVM.23.1.dylib (and its two symlinks) from the same
        -- native build as the llvm-dev macOS kit (the kit's `@rpath/libLLVM.23.1.dylib`
        -- install name resolves to this file's twin). It loads only /usr/lib and
        -- /System, so nothing is declared and nothing is sealed.
        macosx = {
            ["latest"] = { ref = "23.1.3" },
            ["23.1.3"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/libllvm/releases/download/23.1.3/libllvm-23.1.3-macosx-arm64.tar.gz",
                    CN     = "https://gitcode.com/xlings-res/libllvm/releases/download/23.1.3/libllvm-23.1.3-macosx-arm64.tar.gz",
                },
                sha256 = "f09825095b9fc0405cf74deeb7b424680bd3ed31d74a37ba634c87a0c676aead",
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
    -- Derive the extracted top directory from the version instead of a
    -- hardcoded version: the archive's top directory is libllvm-<version>
    -- for every listed release (20.1.7, 23.1.3).
    local src = "libllvm-" .. pkginfo.version()
    if not os.isdir(src) then
        raise("libllvm " .. pkginfo.version() .. ": expected the extracted directory '"
              .. src .. "', which is absent")
    end
    os.tryrm(dir)
    os.mv(src, dir)

    if os.host() == "macosx" then
        -- The Mach-O payload: lib/libLLVM.<major>.<minor>.dylib, <major>.<minor>
        -- being the version's own first two segments.
        local series = pkginfo.version():match("^(%d+%.%d+)")
        local dylib = "libLLVM." .. tostring(series) .. ".dylib"
        if not os.isfile(path.join(dir, "lib", dylib)) then
            raise("libllvm " .. pkginfo.version() .. ": payload has no lib/" .. dylib)
        end
        return true
    end

    local found = false
    local f = io.popen('ls -1 "' .. path.join(dir, "lib") .. '" 2>/dev/null')
    if f then
        for line in f:lines() do
            local name = line:gsub("[\r\n]+$", "")
            if name:match("^libLLVM%.so%..") then
                found = true
                break
            end
        end
        f:close()
    end
    if not found then
        raise("libllvm " .. pkginfo.version() .. ": payload has no lib/libLLVM.so.*")
    end

    -- Stamp this payload's own dependency closure onto its libraries, so they
    -- resolve from our payloads and not from the host's ld.so.cache.
    selfcontain.seal(pkginfo.install_dir())
    return true
end

function config()
    local binding = package.name .. "@" .. pkginfo.version()

    xvm.add(package.name)

    -- declare_libs registers ELF `.so` names for the dependency closure; a
    -- Mach-O payload has none to declare.
    if os.host() ~= "macosx" then
        sysroot.declare_libs(pkginfo.install_dir(), "lib", binding, pkginfo.version())
    end
    return true
end

function uninstall()
    xvm.remove(package.name)
    return true
end
