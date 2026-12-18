package = {
    spec = "1",
    homepage = "https://llvm.org",

    -- Platform version sets differ ON PURPOSE: Linux lists the mesa bundle
    -- (20.1.7.1), 22.1.8 and 23.1.3; macOS and Windows start at 23.1.3 (there is
    -- no macOS/Windows 22.1.8 kit, and 20.1.7.1 is mesa's Linux-only clc bundle).
    platform_versions_diverge = true,

    name = "llvm-dev",
    description = "LLVM and Clang development kit: headers, CMake packages, llvm-config, shared libLLVM and libclang-cpp (20.x is mesa's clc bundle; mcpp bindings: llvm.dev, llvm.libclang)",
    authors = {"LLVM Project", "KhronosGroup"},
    licenses = {"Apache-2.0 WITH LLVM-exception"},
    repo = "https://github.com/llvm/llvm-project",

    type = "package",
    archs = {"x86_64", "aarch64", "arm64"},
    -- dev, deliberately. Nothing a user installs should need this: it is what a
    -- program that links LLVM or Clang as a library BUILDS against, so that the
    -- build has reproducible inputs instead of borrowed host ones.
    --
    -- Two kinds of payload live under this name, and the version tells them apart:
    --
    --   22.1.8, 23.1.3   the development kit: LLVM and Clang as shared libraries
    --                    (libLLVM, libclang-cpp), headers, lib/cmake/llvm and
    --                    lib/cmake/clang, llvm-config; X86, AMDGPU and SPIRV.
    --                    Built from upstream's source by tools/res/graphics/
    --                    build-llvm-family.sh together with the matching libllvm.
    --   20.1.7.1         mesa's clc bundle: the same, plus SPIRV-LLVM-Translator
    --                    and libclc, which mesa's iris and d3d12 need to build.
    --                    Frozen: mesa 26.2.8 is pinned to LLVM 20.1 (libllvm
    --                    20.1.7), and the bundle moves when that pin does.
    --
    -- The translator and libclc are not part of the kit and are not offered for
    -- 22 or 23 (no consumer asks for them); .agents/docs/llvm-dev.md records how
    -- they would be packaged when one does.
    status = "dev",
    categories = {"toolchain", "llvm", "build"},
    keywords = {"llvm", "clang", "libclang-cpp", "libclang", "llvm-config", "cmake", "libclc", "spirv", "mesa", "build-only", "mcpp"},

    -- No `programs` and no `xvm_enable`, exactly as libllvm does it — and that
    -- omission is the important line in this file.
    --
    -- The payload ships bin/clang, bin/llvm-config, bin/llvm-spirv and ~100
    -- more. Declaring any of them would collide: `llvm` and `llvm-tools`
    -- already own `clang` and `llvm-config`, and `programs` asserts EXCLUSIVE
    -- ownership -- two packages claiming one shim name is exactly what the
    -- orphan-shim audit exists to catch. Consumers reach these tools by payload
    -- path, which is how build-in-subos.sh already invokes build tools.
    --
    -- config() still registers package.name as a release anchor; see the note
    -- there for why that is required even with no program to shim.



    extensions = {
        autoupdate = {
            source = "https://github.com/xlings-res/llvm-dev/releases",
            -- A version reaches each platform when its kit is built there.
            divergence = "platform",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            x86_64 = "https://github.com/xlings-res/llvm-dev/releases/download/${version}/llvm-dev-${version}-linux-x86_64.tar.gz",
                            aarch64 = "https://github.com/xlings-res/llvm-dev/releases/download/${version}/llvm-dev-${version}-linux-aarch64.tar.gz",
                        },
                        macosx = "https://github.com/xlings-res/llvm-dev/releases/download/${version}/llvm-dev-${version}-macosx-arm64.tar.gz",
                        windows = "https://github.com/xlings-res/llvm-dev/releases/download/${version}/llvm-dev-${version}-windows-x86_64-static.zip",
                    },
                    required = true,
                },
                CN = {
                    url = {
                        linux = {
                            x86_64 = "https://gitcode.com/xlings-res/llvm-dev/releases/download/${version}/llvm-dev-${version}-linux-x86_64.tar.gz",
                            aarch64 = "https://gitcode.com/xlings-res/llvm-dev/releases/download/${version}/llvm-dev-${version}-linux-aarch64.tar.gz",
                        },
                        macosx = "https://gitcode.com/xlings-res/llvm-dev/releases/download/${version}/llvm-dev-${version}-macosx-arm64.tar.gz",
                        windows = "https://gitcode.com/xlings-res/llvm-dev/releases/download/${version}/llvm-dev-${version}-windows-x86_64-static.zip",
                    },
                    required = true,
                },
            },
            verify = "sha256-sidecar",
        },
    },

    xpm = {
        linux = {
            -- gcc-runtime, and this is the promised payoff of the #560 fix.
            --
            -- 20.1.7 had to declare the whole `xim:gcc@16.1.0` toolchain, because
            -- that payload was compiled by gcc 16 (its libstdc++ ABI was 16's)
            -- and gcc 15.1.0 could not build LLVM here at all -- its frozen
            -- include-fixed/pthread.h shadowed the sysroot and libstdc++'s own
            -- <ext/concurrence.h> stopped compiling.
            --
            -- pkgs/g/gcc.lua now prunes that header, so 20.1.7.1 is built by gcc
            -- 15.1.0 and the dep is the runtime libraries alone. Measured on the
            -- payload rather than assumed:
            --
            --   objdump -p lib/libLLVM.so | grep GLIBCXX_  ->  max 3.4.30
            --
            -- which gcc-runtime 15.1.0 satisfies comfortably. A floor, not a pin:
            -- libstdc++ is backward compatible, so a newer runtime also serves.
            -- glibc@>=2.44 is the measured floor of the 22.1.8 and 23.1.3 kit:
            -- libLLVM.so and llvm-exegesis import `cosh` and `sinh` at
            -- GLIBC_2.44 (the versions glibc 2.44 added), the newest symbol
            -- version in the payload; the C++ side is GLIBCXX_3.4.30 /
            -- CXXABI_1.3.13, which gcc-runtime 15.1.0 defines. `deps` is read per
            -- platform, so the floor of the newest payload is the platform's:
            -- 20.1.7.1 (floor 2.38 when it was built) now resolves glibc 2.44 as
            -- well, which is what its one consumer, the mesa build's SubOS,
            -- already has. Its asset is untouched.
            deps = { "xim:gcc-runtime@>=15", "xim:glibc@>=2.44" },
            exports = {
                runtime = { libdirs = { "lib" } },
            },
            ["latest"] = { ref = "23.1.3" },
            -- 20.1.7.1: upstream llvm-project is 20.1.7, the fourth component is
            -- ours. It is a different payload, not a rebuild of the same thing:
            --
            --   20.1.7    X86;SPIRV,        built by gcc 16.1.0
            --   20.1.7.1  X86;AMDGPU;SPIRV, built by gcc 15.1.0
            --
            -- AMDGPU is the load-bearing addition. 20.1.7 was built on the theory
            -- that AMDGPU "is libllvm's axis" -- but the libllvm payload is a
            -- lib/ directory with no headers, no LLVMConfig.cmake and no
            -- llvm-config, so meson's two LLVM detection methods can never find
            -- it. libllvm cannot be a BUILD input at all.
            --
            -- So mesa's configure walked past it and reported
            -- `llvm-config found: YES (/usr/bin/llvm-config) 18.1.3` -- the
            -- HOST's LLVM 18, while this index ships libllvm 20.1.7. A libgallium
            -- linked that way needs libLLVM.so.18.1, which does not exist here,
            -- so the payload could not have loaded.
            --
            -- 20.1.7 is REPLACED here, not kept alongside, and that is a
            -- limitation of the recipe rather than a judgement about the payload.
            --
            -- `deps` is declared per PLATFORM, not per version. 20.1.7 was built
            -- by gcc 16 and genuinely needs gcc 16's libstdc++; 20.1.7.1 needs
            -- only gcc-runtime@>=15. One `deps` list cannot be true of both, and
            -- offering a version whose declared deps are wrong is worse than not
            -- offering it -- it resolves, installs, and fails at load on a
            -- GLIBCXX symbol.
            --
            -- The published asset is untouched and still downloadable; anything
            -- that pinned it keeps working. Only this index stops advertising it.
            ["20.1.7.1"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/llvm-dev/releases/download/20.1.7.1/llvm-dev-20.1.7.1-linux-x86_64.tar.gz",
                    CN     = "https://gitcode.com/xlings-res/llvm-dev/releases/download/20.1.7.1/llvm-dev-20.1.7.1-linux-x86_64.tar.gz",
                },
                sha256 = { x86_64 = "5a00dd63168c7520d972f142dabf3f3ae79edc38f58a3f4740999e9264c3a99e" },
            },

            -- 22.1.8 and 23.1.3: the development kit, one upstream release each
            -- (llvm-project's own source, digest in tools/res/inputs.txt), built
            -- by tools/res/graphics/build-llvm-family.sh in the resource factory
            -- (`tools/res/build.sh llvm-dev <version> <out>`). x86_64 builds with
            -- gcc 15.1.0; aarch64 has no gcc 15 in the index and builds with
            -- 16.2.0 (the same compiler as libllvm 20.1.7's aarch64 payload), so
            -- the deps above describe both.
            --
            -- The key is the upstream version: the fourth segment of 20.1.7.1 is
            -- not a convention to follow (spec 2 creates no packaging versions);
            -- a rebuild of the same upstream release is a `revision`.
            ["22.1.8"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/llvm-dev/releases/download/22.1.8/llvm-dev-22.1.8-linux-x86_64.tar.gz",
                    CN     = "https://gitcode.com/xlings-res/llvm-dev/releases/download/22.1.8/llvm-dev-22.1.8-linux-x86_64.tar.gz",
                },
                sha256 = { x86_64 = "bacd996f8dc4fe60cb0d17d3c719b19c4dfaa847605715fbe35b6889eccb47af" },
            },
            ["23.1.3"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/llvm-dev/releases/download/23.1.3/llvm-dev-23.1.3-linux-x86_64.tar.gz",
                        CN     = "https://gitcode.com/xlings-res/llvm-dev/releases/download/23.1.3/llvm-dev-23.1.3-linux-x86_64.tar.gz",
                    },
                    sha256 = "a164433e3cfef68a2c925f4d1b414803ee94a043da23bcfbf37fb96c7ed9b24f",
                },
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/llvm-dev/releases/download/23.1.3/llvm-dev-23.1.3-linux-aarch64.tar.gz",
                        CN     = "https://gitcode.com/xlings-res/llvm-dev/releases/download/23.1.3/llvm-dev-23.1.3-linux-aarch64.tar.gz",
                    },
                    sha256 = "df4805221b1000dfbc54bcb572948d92bb8fd6a26cb3fd4ce8cbf5ca145a43dc",
                },
            },
        },

        -- macOS arm64: the same development kit, built natively on a hosted
        -- macos-15 runner by tools/res/graphics/build-llvm-family-native.py
        -- (.github/workflows/res-build-native.yml) and reviewed from its draft
        -- release before it was added to the 23.1.3 release. Apple Clang and the
        -- Xcode SDK's libc++; shared libLLVM.23.1.dylib, libclang-cpp.23.1.dylib
        -- and libclang.dylib, RTTI on, X86;AMDGPU;SPIRV, plugins on, deployment
        -- target 14.0. Measured on the archive: every Mach-O loads only
        -- /usr/lib, /System and its own @rpath libraries (rpath
        -- @loader_path/../lib), so there is nothing to declare: no deps, and no
        -- elfpatch-style closure to seal. mcpp:c++-abi=libc++, mcpp:c-abi=libSystem.
        macosx = {
            ["latest"] = { ref = "23.1.3" },
            ["23.1.3"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/llvm-dev/releases/download/23.1.3/llvm-dev-23.1.3-macosx-arm64.tar.gz",
                    CN     = "https://gitcode.com/xlings-res/llvm-dev/releases/download/23.1.3/llvm-dev-23.1.3-macosx-arm64.tar.gz",
                },
                sha256 = "452ba92aaea4fedd42199de9a67395233bcbf04118b8336b999ee88da10e1017",
            },
        },

        -- Windows x86_64: the STATIC kit, built natively on a hosted
        -- windows-2022 runner by the same script and reviewed from its draft
        -- release before publication. clang-cl /MD; LLVM*.lib and clang*.lib
        -- component libraries, LLVM-C.dll + LLVM-C.lib and libclang.dll +
        -- libclang.lib (the C APIs), RTTI on, X86;AMDGPU;SPIRV, plugins off.
        -- A shared (C++ DLL) Windows kit is not published: it does not
        -- compile on 23.1.3. Only the tools a consumer asks for are installed
        -- (clang, llvm-config, llvm-tblgen; 1.3 GiB instead of 3.4 GiB), and
        -- the installed CMake packages list exactly those.
        -- The binaries import the Visual C++ runtime (/MD): it is declared as
        -- `xim:vcruntime` and placed app-local beside them by install(); it
        -- is never in the archive.
        windows = {
            deps = {
                runtime = { "xim:vcruntime" },
            },
            ["latest"] = { ref = "23.1.3" },
            ["23.1.3"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/llvm-dev/releases/download/23.1.3/llvm-dev-23.1.3-windows-x86_64-static.zip",
                    CN     = "https://gitcode.com/xlings-res/llvm-dev/releases/download/23.1.3/llvm-dev-23.1.3-windows-x86_64-static.zip",
                },
                sha256 = "d5d3b8fe2b1856d8bfae30974db4331153004f8fbf68f5f66340692449650271",
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.libxpkg.log")
import("xim.pkgindex.selfcontain")

function install()
    local src = pkginfo.install_file():replace(".tar.gz", ""):replace(".zip", "")
    if not os.isdir(src) then
        -- Identified by content, not by name: the extraction directory is
        -- shared, so "the only directory there" is not a usable rule. What
        -- makes a directory this payload is that it holds the library mesa
        -- actually asks for.
        local base = path.directory(src)
        local found = nil
        for _, d in ipairs(os.dirs(path.join(base, "*"))) do
            if os.isfile(path.join(d, "lib", __root_marker())) then found = d; break end
        end
        if not found then
            raise("cannot find the payload root under '" .. base
                  .. "': no extracted directory contains lib/" .. __root_marker())
        end
        src = found
    end

    os.tryrm(pkginfo.install_dir())
    os.mv(src, pkginfo.install_dir())

    local mesa_bundle = __is_mesa_bundle()
    if mesa_bundle then __relocate_pc() end
    -- seal() writes an ELF dependency closure (RUNPATH) onto the payload; a
    -- Mach-O kit already carries @rpath/@loader_path and loads only system
    -- libraries, so there is nothing to seal there.
    if os.host() == "linux" then
        selfcontain.seal(pkginfo.install_dir())
    end

    -- Assert what the consumer will ask for, by the name it asks for it.
    --
    -- A missing one here is silent otherwise: the consumer's configure reports
    -- `Dependency libclc found: NO` or `Could not find a package configuration
    -- file provided by "LLVM"`, and the error names the consumer rather than
    -- this package.
    local want = {
        { "lib/" .. __root_marker(), "cpp.find_library('clang-cpp')  meson.build:1900; find_package(Clang)" },
    }
    if mesa_bundle then
        -- mesa's clc chain (20.x only: the translator and libclc are not in the kit)
        want[#want + 1] = { "lib/libLLVMSPIRVLib.so",    "dependency('LLVMSPIRVLib')     meson.build:1882" }
        want[#want + 1] = { "share/pkgconfig/libclc.pc", "dependency('libclc')           meson.build:850"  }
    elseif os.host() == "windows" then
        -- The static kit: no shared C++ library; the C API DLLs and the
        -- component libraries are what a consumer links.
        want[#want + 1] = { "bin/llvm-config.exe",                   "llvm-config --libs --system-libs" }
        want[#want + 1] = { "bin/clang.exe",                         "the kit's compiler" }
        want[#want + 1] = { "bin/LLVM-C.dll",                        "the LLVM C API runtime" }
        want[#want + 1] = { "lib/LLVM-C.lib",                        "the LLVM C API import library" }
        want[#want + 1] = { "bin/libclang.dll",                      "the libclang C API runtime" }
        want[#want + 1] = { "lib/LLVMCore.lib",                      "find_package(LLVM) component libraries" }
        want[#want + 1] = { "lib/cmake/llvm/LLVMConfig.cmake",       "find_package(LLVM CONFIG)" }
        want[#want + 1] = { "lib/cmake/clang/ClangConfig.cmake",     "find_package(Clang CONFIG)" }
        want[#want + 1] = { "include/llvm/IR/Module.h",              "#include <llvm/IR/Module.h>" }
        want[#want + 1] = { "include/clang/Basic/Version.h",         "#include <clang/Basic/Version.h>" }
    else
        want[#want + 1] = { "bin/llvm-config",                       "dependency('llvm', method: 'config-tool')" }
        want[#want + 1] = { "lib/" .. __libllvm(),                   "find_package(LLVM); llvm-config --link-shared" }
        want[#want + 1] = { "lib/cmake/llvm/LLVMConfig.cmake",       "find_package(LLVM CONFIG)" }
        want[#want + 1] = { "lib/cmake/clang/ClangConfig.cmake",     "find_package(Clang CONFIG)" }
        want[#want + 1] = { "include/llvm/IR/Module.h",              "#include <llvm/IR/Module.h>" }
        want[#want + 1] = { "include/clang/Basic/Version.h",         "#include <clang/Basic/Version.h>" }
    end
    for _, w in ipairs(want) do
        if not os.isfile(path.join(pkginfo.install_dir(), w[1])) then
            raise("llvm-dev payload is missing " .. w[1] .. " -- " .. w[2])
        end
    end

    if os.host() == "windows" then
        -- App-local Visual C++ runtime: the loader looks beside the executable
        -- first, so clang.exe, llvm-config.exe, LLVM-C.dll and libclang.dll
        -- (all in bin/) find it however the process was started.
        local crt = pkginfo.dep_install_dir("xim:vcruntime")
        if not crt then
            raise("llvm-dev: the xim:vcruntime payload directory is missing")
        end
        local dlls = fs.files(crt .. "/bin") or {}
        if #dlls == 0 then
            raise("llvm-dev: xim:vcruntime/bin holds no DLLs at " .. crt)
        end
        for _, dll in ipairs(dlls) do
            os.cp(dll, path.join(pkginfo.install_dir(), "bin"))
        end
    end

    if mesa_bundle then
        log.info("llvm-dev: build-time inputs in place (clang-cpp, LLVMSPIRVLib, libclc)")
    else
        log.info("llvm-dev: development kit in place (libLLVM, libclang-cpp, llvm-config, CMake packages)")
    end
    log.warn("llvm-dev is a BUILD-time package. It registers no programs; reach "
             .. "its tools by payload path. It must not appear in a shipped "
             .. "payload's runtime closure.")
    return true
end

-- A release anchor, not a program.
--
-- xvm.add(package.name) with no bindir registers the NAME and its version
-- without creating a shim -- the same thing libllvm and glibc do, and what
-- doctor reports as "release anchor: registers no program of its own". It is
-- required by Spec D1, and it is also what makes `xlings remove llvm-dev`
-- resolvable instead of failing with "removal version is not registered"
-- (openxlings/xlings#503).
function config()
    xvm.add(package.name)
    return true
end

function uninstall()
    xvm.remove(package.name)
    return true
end

-- private

-- The shared-library names of this platform's kit: ELF `.so` on Linux, the
-- unversioned `.dylib` symlinks on macOS.
function __clang_cpp()
    return os.host() == "macosx" and "libclang-cpp.dylib" or "libclang-cpp.so"
end

-- The file that identifies the payload root: the shared clang-cpp of the
-- shared kits, libclang's import library for the static Windows kit.
function __root_marker()
    if os.host() == "windows" then return "libclang.lib" end
    return __clang_cpp()
end

function __libllvm()
    return os.host() == "macosx" and "libLLVM.dylib" or "libLLVM.so"
end

-- 20.x is mesa's clc bundle (translator and libclc beside LLVM); every later
-- version is the development kit. The published payloads are keyed by version
-- and never change, so this is a fact about the versions, not a setting.
function __is_mesa_bundle()
    return pkginfo.version():match("^20%.") ~= nil
end

-- libclc.pc carries the absolute paths of the machine that built it.
--
-- pkg-config hands `includedir` and `libexecdir` straight to mesa, and mesa
-- passes libexecdir to its own build as the place to find
-- `spirv-mesa3d-.spv`. Left alone, the paths point at the builder's
-- /tmp/.../gfxwork/dist tree, which exists nowhere -- and the failure is a
-- missing bitcode file reported by mesa, three layers from the cause.
--
-- Rewritten by hand rather than through elfpatch.relocate_build_paths: that
-- helper anchors on a marker inside a payload it can enumerate as ELF, and this
-- is a text file whose prefix is simply whatever the build directory was. The
-- pkg-config prefix convention gives us a cleaner fix anyway -- make the paths
-- relative to the file's own location.
function __relocate_pc()
    local pc = path.join(pkginfo.install_dir(), "share", "pkgconfig", "libclc.pc")
    if not os.isfile(pc) then
        log.warn("no libclc.pc in the payload; mesa's dependency('libclc') will not resolve")
        return
    end

    local dir = pkginfo.install_dir()
    local content = io.readfile(pc)
    if not content or content == "" then
        raise("libclc.pc is empty")
    end

    -- Both keys, anchored at line start so a path appearing inside Cflags is
    -- not rewritten twice.
    --
    -- The leading newline is a deliberate trick: `\n<key>=` is the only anchor
    -- that cannot match mid-line, but it would then miss a key on the FIRST
    -- line. Prepending one newline makes every line uniform, and it comes off
    -- again below. The obvious alternative, `content:startswith(...)`, is not
    -- available here -- string has no such method in the recipe sandbox, and it
    -- failed at install time with "attempt to call a nil value".
    local inc     = path.join(dir, "include")
    local libexec = path.join(dir, "share", "clc")
    local body = "\n" .. content
    body = body:gsub("\nincludedir=[^\n]*", "\nincludedir=" .. inc)
    body = body:gsub("\nlibexecdir=[^\n]*", "\nlibexecdir=" .. libexec)
    io.writefile(pc, body:sub(2))

    -- Assert it, because a gsub that matched nothing writes the file back
    -- unchanged and reports success.
    local after = io.readfile(pc) or ""
    if after:find("gfxwork", 1, true) or not after:find(dir, 1, true) then
        raise("libclc.pc still carries build-machine paths after relocation")
    end
    log.info("libclc.pc relocated to " .. dir)
end
