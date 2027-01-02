package = {
    spec = "1",
    homepage = "https://llvm.org",

    -- Platform version sets differ ON PURPOSE: macOS does not carry 23.1.6.
    -- Every payload of this recipe is carved from upstream's release for its
    -- host, and llvm-project's llvmorg-23.1.6 release publishes no macOS
    -- binary; macOS keeps 23.1.3 until one exists.
    platform_versions_diverge = true,

    name = "llvm",
    description = "LLVM compiler infrastructure and toolchain",
    maintainers = {"LLVM Project"},
    licenses = {"Apache-2.0 WITH LLVM-exception"},
    repo = "https://github.com/llvm/llvm-project",
    docs = "https://llvm.org/docs/",

    type = "package",
    archs = {"x86_64", "arm64", "aarch64"},
    status = "stable",
    categories = {"compiler", "toolchain", "llvm"},
    keywords = {"llvm", "clang", "lld", "compiler", "linker"},

    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/xlings-res/llvm/releases",
            verify = "sha256-sidecar",
            -- A version reaches each platform when upstream's release has
            -- its binary (llvmorg-23.1.6 has none for macOS).
            divergence = "platform",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/xlings-res/llvm/releases/download/${version}/llvm-${version}-linux-x86_64.tar.gz",
                            aarch64 = "https://github.com/xlings-res/llvm/releases/download/${version}/llvm-${version}-linux-aarch64.tar.gz",
                        },
                        macosx = "https://github.com/xlings-res/llvm/releases/download/${version}/llvm-${version}-macosx-arm64.tar.xz",
                        windows = {
                            x86_64 = "https://github.com/xlings-res/llvm/releases/download/${version}/llvm-${version}-windows-x86_64.zip",
                            aarch64 = "https://github.com/xlings-res/llvm/releases/download/${version}/llvm-${version}-windows-aarch64.zip",
                        },
                        openkal = {
                            x86_64 = "https://github.com/xlings-res/llvm/releases/download/${version}/llvm-${version}-openkal-x86_64.tar.gz",
                            aarch64 = "https://github.com/xlings-res/llvm/releases/download/${version}/llvm-${version}-openkal-aarch64.tar.gz",
                        },
                    },
                },
                CN = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://gitcode.com/xlings-res/llvm/releases/download/${version}/llvm-${version}-linux-x86_64.tar.gz",
                            aarch64 = "https://gitcode.com/xlings-res/llvm/releases/download/${version}/llvm-${version}-linux-aarch64.tar.gz",
                        },
                        macosx = "https://gitcode.com/xlings-res/llvm/releases/download/${version}/llvm-${version}-macosx-arm64.tar.xz",
                        windows = {
                            x86_64 = "https://gitcode.com/xlings-res/llvm/releases/download/${version}/llvm-${version}-windows-x86_64.zip",
                            aarch64 = "https://gitcode.com/xlings-res/llvm/releases/download/${version}/llvm-${version}-windows-aarch64.zip",
                        },
                        openkal = {
                            x86_64 = "https://gitcode.com/xlings-res/llvm/releases/download/${version}/llvm-${version}-openkal-x86_64.tar.gz",
                            aarch64 = "https://gitcode.com/xlings-res/llvm/releases/download/${version}/llvm-${version}-openkal-aarch64.tar.gz",
                        },
                    },
                },
            },
        },
    },

    xpm = {
        linux = {
            -- slim self-contained toolchain carved from the upstream full release
            -- (same as mac/win, via build-llvm-subpkg.sh --pkg llvm). xim:linux-headers
            -- is a thin delegator to scode:linux-headers, so the install-test harness
            -- registers the scode sub-index (see .github/scripts).
            deps = {
                "xim:glibc@>=2.39",
                "xim:linux-headers@5.11.1",
                "xim:zlib@1.3.1",
                "xim:libxml2@2.13.5",
                -- clang-22 links libstdc++.so.6 dynamically; clang-20 carried a
                -- static C++ runtime and needed nothing. Nothing else in this
                -- dep list ships libstdc++, so without this the 22.1.8 clang
                -- cannot start at all on a machine that has no system
                -- libstdc++ -- which is every clean machine. It has to be a
                -- declared dep rather than a later `xlings install
                -- gcc-runtime`: the RPATH is baked at llvm install time, so a
                -- runtime that arrives afterwards is invisible to the loader.
                "xim:gcc-runtime@15.1.0",
            },
            -- Revision 1 regenerates Linux compiler cfgs with strict managed
            -- header search. The published archives and their digests remain
            -- unchanged; resource-map restructuring alone needs no revision.
            --
            -- `latest` is the line's default and must resolve on every
            -- platform: 23.1.3 does, 23.1.6 does not (LLVM publishes no macOS
            -- binary for it), so 23.1.6 stays selectable by exact version only.
            ["latest"] = { ref = "23.1.3" },
            ["20.1.7"] = {
                revision = 1,
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/llvm/releases/download/20.1.7/llvm-20.1.7-linux-x86_64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/llvm/releases/download/20.1.7/llvm-20.1.7-linux-x86_64.tar.gz",
                    },
                    sha256 = "85ca8484a423c786e0aa6d996a221771a9082beaa23922ccf488caf21df1e133",
                },
            },
            ["22.1.8"] = {
                revision = 1,
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/llvm/releases/download/22.1.8/llvm-22.1.8-linux-x86_64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/llvm/releases/download/22.1.8/llvm-22.1.8-linux-x86_64.tar.gz",
                    },
                    sha256 = "d2cb36aec404155bcf423c786ef835c17fddd2b92389cee289177bd21a335376",
                },
            },
            -- 23.1.3: the first release carrying the macOS 27 arm64e.x1
            -- ld64.lld fix (llvm-project#222721 via ee66426); mcpp#669 moves
            -- its LLVM line to it. Its shared libraries ship with $ORIGIN
            -- RUNPATH (set by the carve), so the archive is self-contained
            -- without the install-time rpath rewrite.
            --
            -- Revision 2 (same version key, new asset, the glibc 2.44.3
            -- form): the r1 payload linked a plain C program for
            -- aarch64-windows-gnu with clang's own `libclang_rt.builtins.a`
            -- nowhere in its archive, so the link failed on every Linux host
            -- that declared the row. r2 injects the MinGW-w64 sysroot's
            -- `aarch64-w64-windows-gnu` and `x86_64-w64-windows-gnu`
            -- builtins beside clang's own (source payload and per-file
            -- hashes: .agents/tools/ of the xim-pkgindex tree that published
            -- it), nothing else in the archive differs.
            --
            -- Revision 3: the r2 archives broke the index-wide install
            -- convention — the archive's top-level directory must equal the
            -- asset file name minus its extension (install() derives the
            -- extracted directory that way) — by keeping the r1 inner
            -- directory name, so every install of r2 moved nothing and the
            -- config hook found an empty bin. r3 renames the inner directory
            -- to carry -r3; the payload bytes are otherwise the r2 injection,
            -- unchanged. The r2 assets stay published, so a cached index
            -- still gets the bytes its hash names; r1/r2 pins likewise stay
            -- installable.
            --
            -- Revision 4 changes the Windows archive alone (the windows
            -- section's note). A corrective revision is the version's, on
            -- every platform that carries it, so this entry states 4 over the
            -- revision 3 archives, unchanged; their lld already answers to
            -- every name the driver asks for.
            ["23.1.3"] = {
                -- floor: r1 lacks the windows-gnu builtins and r2 installs nothing.
                revision = 4,
                floor = 3,
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/llvm/releases/download/23.1.3-r3/llvm-23.1.3-r3-linux-x86_64.tar.gz",
                        CN     = "https://gitcode.com/xlings-res/llvm/releases/download/23.1.3-r3/llvm-23.1.3-r3-linux-x86_64.tar.gz",
                    },
                    sha256 = "7fe4389e2a376d1a82bd6ecf225cbaf8c0a5af8accf96a4f091cb643aacaa08c",
                },
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/llvm/releases/download/23.1.3-r3/llvm-23.1.3-r3-linux-aarch64.tar.gz",
                        CN     = "https://gitcode.com/xlings-res/llvm/releases/download/23.1.3-r3/llvm-23.1.3-r3-linux-aarch64.tar.gz",
                    },
                    sha256 = "14e3ff7785a0862f92411a43fc552ad9333ce700a92030fef696a4dfef703ec4",
                },
            },
            ["23.1.6"] = {
                -- Carved from upstream's release by tools/res/build.sh
                -- (`llvm 23.1.6`), with the MinGW-w64 sysroot's windows-gnu
                -- builtins that 23.1.3 revision 2 added; the llvm gate of
                -- .agents/tools/verify-toolchain.sh passed on each.
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/llvm/releases/download/23.1.6/llvm-23.1.6-linux-x86_64.tar.gz",
                        CN     = "https://gitcode.com/xlings-res/llvm/releases/download/23.1.6/llvm-23.1.6-linux-x86_64.tar.gz",
                    },
                    sha256 = "77babef27e18e3efadb3261489e63832fc2d393ce77368c542a406d2836401f4",
                },
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/llvm/releases/download/23.1.6/llvm-23.1.6-linux-aarch64.tar.gz",
                        CN     = "https://gitcode.com/xlings-res/llvm/releases/download/23.1.6/llvm-23.1.6-linux-aarch64.tar.gz",
                    },
                    sha256 = "4c01ad73f71de070b6dd91d1d5dc1d3d29924e5fc844af918675f2c7d88c7818",
                },
            },
        },
        -- macOS ships a slim, self-contained toolchain carved from the upstream
        -- full release (the 1.4GB upstream monolith is no longer mirrored):
        -- clang/lld/binutils + compiler-rt + libc++ (headers/libs + share/libc++
        -- std modules), with the static .a libs, lldb and clang extra tools
        -- dropped. Built via .agents/tools/build-llvm-subpkg.sh (--pkg llvm).
        macosx = {
            ["latest"] = { ref = "23.1.3" },
            ["20.1.7"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/llvm/releases/download/20.1.7/llvm-20.1.7-macosx-arm64.tar.xz",
                    CN = "https://gitcode.com/xlings-res/llvm/releases/download/20.1.7/llvm-20.1.7-macosx-arm64.tar.xz",
                },
                sha256 = nil,
            },
            ["22.1.8"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/llvm/releases/download/22.1.8/llvm-22.1.8-macosx-arm64.tar.xz",
                    CN = "https://gitcode.com/xlings-res/llvm/releases/download/22.1.8/llvm-22.1.8-macosx-arm64.tar.xz",
                },
                sha256 = nil,
            },
            -- Revision 2 (same version key, new asset): the MinGW-w64
            -- builtins injection of the Linux r2 payload, same rationale as
            -- the linux section's note. Revision 3: the r2 archive broke the
            -- install convention the index-wide install() relies on (the
            -- top-level directory must equal the asset file name minus its
            -- extension); r3 renames the inner directory, payload otherwise
            -- unchanged — same rationale as the linux section's note.
            -- Revision 4: the revision 3 archive, unchanged (the linux
            -- section's note).
            ["23.1.3"] = {
                -- floor: r1 lacks the windows-gnu builtins and r2 installs nothing.
                revision = 4,
                floor = 3,
                url = {
                    GLOBAL = "https://github.com/xlings-res/llvm/releases/download/23.1.3-r3/llvm-23.1.3-r3-macosx-arm64.tar.xz",
                    CN     = "https://gitcode.com/xlings-res/llvm/releases/download/23.1.3-r3/llvm-23.1.3-r3-macosx-arm64.tar.xz",
                },
                -- Fixed by content (SPEC-006 §4.6); new entries no longer ship
                -- with sha256 = nil (xim-pkgindex#27 covers backfilling the
                -- old ones).
                sha256 = "80a3df1d3dbbaa33ba18ef371edc220d59f1dffdedeefd3c552059a24458879e",
            },
        },
        windows = {
            ["latest"] = { ref = "23.1.3" },
            -- 20.1.7 and 22.1.8 are carved from upstream Windows builds made
            -- without zlib and zstd: their lld reads no compressed debug
            -- section, which the same versions read on Linux and macOS
            -- (measured 2026-11-19). Upstream's 23.1.3 is built with both.
            ["20.1.7"] = "XLINGS_RES",
            ["22.1.8"] = "XLINGS_RES",
            -- Revision 2 leaves the shared template (a corrective asset
            -- lives under its own release tag, which no template spelling
            -- reaches) for the explicit asset, same rationale as the linux
            -- section's note. Revision 3 restores the top-level-directory
            -- convention the r2 zip broke, same rationale as the linux
            -- section's note.
            --
            -- Revision 4 adds bin/ld.lld.exe, bin/ld64.lld.exe and
            -- bin/wasm-ld.exe to the r3 archive: the files of these names in
            -- upstream's release, each the program r3 ships as lld-link.exe.
            -- clang's driver links an ELF target with ld.lld, Mach-O with
            -- ld64.lld and WebAssembly with wasm-ld, looking beside itself
            -- first and then on PATH; r3 carried none of them, so a link for
            -- x86_64-freebsd on a Windows host ran the ld.lld of the host's
            -- PATH, one without zlib, and stopped at the base's compressed
            -- crtend.o (mcpp-platforms run 44123489011), while r3's own lld
            -- reads zlib and zstd. Every installed r3 links that way, hence
            -- the floor. Derived from the r3 archive by tools/res/build.sh
            -- (`llvm 23.1.3-r4`); no other file changed.
            --
            -- Windows on ARM64 (mcpp-community/mcpp design 2026-12-18 §11.1):
            -- carved from upstream's aarch64-pc-windows-msvc release by
            -- tools/res/build.sh (`LLVM_HOSTS=windows-aarch64 llvm 23.1.3`),
            -- with the lld names revision 4 adds; the revision is the
            -- version's, as on Linux.
            ["23.1.3"] = {
                revision = 4,
                floor = 4,
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/llvm/releases/download/23.1.3-r4/llvm-23.1.3-r4-windows-x86_64.zip",
                        CN     = "https://gitcode.com/xlings-res/llvm/releases/download/23.1.3-r4/llvm-23.1.3-r4-windows-x86_64.zip",
                    },
                    sha256 = "b811d386a32920f1a382e69275b1a387f902d1a13e0be8314fd0de39b324188f",
                },
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/llvm/releases/download/23.1.3/llvm-23.1.3-windows-aarch64.zip",
                        CN     = "https://gitcode.com/xlings-res/llvm/releases/download/23.1.3/llvm-23.1.3-windows-aarch64.zip",
                    },
                    sha256 = "d9c80eceef750789df7dea15f5d6f28f750088ceecac5573351e011e38a3338a",
                },
            },
            ["23.1.6"] = {
                -- Carved from upstream's release by tools/res/build.sh
                -- (`llvm 23.1.6`), with bin/ld.lld.exe, bin/ld64.lld.exe and
                -- bin/wasm-ld.exe as 23.1.3 revision 4 added them.
                url = {
                    GLOBAL = "https://github.com/xlings-res/llvm/releases/download/23.1.6/llvm-23.1.6-windows-x86_64.zip",
                    CN     = "https://gitcode.com/xlings-res/llvm/releases/download/23.1.6/llvm-23.1.6-windows-x86_64.zip",
                },
                sha256 = "348ea65f4e24e2e6ac0989ec8e13f27a2580d8ee3b001b900ec0a99003803736",
            },
        },
        -- The compiler as an image (tools/res/build.sh, `llvm-openkal`): clang, lld and the binary tools in LLVM's one
        -- multi-call program, for x86-64, AArch64 and WebAssembly, with clang's own headers. It is the compiler of a
        -- system that starts images itself; the C and C++ library and the link of an image are mcpp's and its platform's.
        -- An environment that takes packages from openkal first gets it on every system.
        openkal = {
            deps = { runner = "xim:okrun@>=0.10.0" },
            ["latest"] = { ref = "23.1.3" },
            -- Revision 1: the archive unchanged, and `llvm-dlltool` and `llvm-lib` among the names. A build for Windows makes
            -- the import libraries of the system with the first, and looks for it beside the compiler.
            ["23.1.3"] = {
                revision = 1,
                floor = 1,
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/llvm/releases/download/23.1.3/llvm-23.1.3-openkal-x86_64.tar.gz",
                        CN     = "https://gitcode.com/xlings-res/llvm/releases/download/23.1.3/llvm-23.1.3-openkal-x86_64.tar.gz",
                    },
                    sha256 = "fc42da08b5b571354a0bb5ce36b17b3beddb76028670b6034e8a7da363625511",
                },
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/llvm/releases/download/23.1.3/llvm-23.1.3-openkal-aarch64.tar.gz",
                        CN     = "https://gitcode.com/xlings-res/llvm/releases/download/23.1.3/llvm-23.1.3-openkal-aarch64.tar.gz",
                    },
                    sha256 = "bd7fd2c23a4beff086ac335c1b30cd7a468c1bfdcab00be78adba644862c6c60",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.libxpkg.log")
import("xim.libxpkg.fs")
import("xim.libxpkg.system")

-- The image is the tool it is started as.
local image_tools = {
    "clang", "clang++", "clang-cpp", "clang-scan-deps", "lld", "ld.lld", "ld64.lld", "lld-link", "wasm-ld",
    "llvm-ar", "llvm-ranlib", "llvm-lib", "llvm-dlltool", "llvm-nm", "llvm-objcopy", "llvm-strip",
}

local function is_image() return pkginfo.platform() == "openkal" end

-- Where the system starts images itself a build starts `bin/clang++` by its path, so the names are there as well;
-- elsewhere a runner starts the program and is given the name.
local function name_image_tools()
    if system.platform() ~= "openkal" then return end
    for _, tool in ipairs(image_tools) do
        fs.symlink("llvm", path.join(pkginfo.install_dir(), "bin", tool))
    end
end

local alias_apps = {
    {name = "cc", alias = "clang"},
    {name = "c++", alias = "clang++"},
    {name = "ar", alias = "llvm-ar"},
    {name = "ranlib", alias = "llvm-ranlib"},
    {name = "strip", alias = "llvm-strip"},
    {name = "nm", alias = "llvm-nm"},
}

local alias_apps_windows = {
    {name = "cc", alias = "clang.exe"},
    {name = "c++", alias = "clang++.exe"},
    {name = "cl", alias = "clang-cl.exe"},
    {name = "link", alias = "lld-link.exe"},
    {name = "ar", alias = "llvm-ar.exe"},
    {name = "ranlib", alias = "llvm-ranlib.exe"},
    {name = "strip", alias = "llvm-strip.exe"},
    {name = "nm", alias = "llvm-nm.exe"},
    {name = "lib", alias = "llvm-lib.exe"},
    {name = "rc", alias = "llvm-rc.exe"},
}

local function is_registerable_bin(pathname)
    local name = path.filename(pathname)
    if name == nil or name == "" then
        return false
    end
    if name:sub(-4) == ".cfg" then
        return false
    end
    -- What a file IS decides this, not what host we happen to be on.
    --
    -- Both tests below used to be gated on `os.host() == "windows"`, which
    -- reads as "these shapes only occur there". They do not: a store carried
    -- over from another machine, or a Windows-targeted test run against a
    -- real home, leaves a Windows payload in a Linux store. The gate then let
    -- `libomp.dll` and `libiomp5md.dll` be registered as PROGRAMS on Linux,
    -- and `clang.exe` as a program named `clang.exe`, which no user will ever
    -- type. 29 registrations, none of them runnable.
    if name:sub(-4):lower() == ".dll" then
        return false        -- a library is never a program, on any host
    end
    if os.host() ~= "windows" and name:sub(-4):lower() == ".exe" then
        return false        -- cannot run here; registering it helps nobody
    end
    return os.isfile(pathname)
end

-- Split a bin/ filename into the name to register and the alias to point at.
-- Returns (name, alias) where alias is nil when the two are the same, so
-- non-Windows registration is byte-for-byte what it was before.
local function program_target_name(filename)
    -- Host-independent for the same reason as above: the extension belongs to
    -- the file. Non-Windows hosts no longer reach this with a `.exe` at all
    -- (is_registerable_bin drops them), so nothing changes there.
    if filename:sub(-4):lower() == ".exe" then
        return filename:sub(1, -5), filename
    end
    return filename, nil
end

local function collect_bin_apps(bindir)
    local apps = {}
    local cmd
    if os.host() == "windows" then
        -- Backslashes are mandatory here. `dir` is a cmd.exe builtin and
        -- treats "/" as its switch introducer, while libxpkg's path.join
        -- always joins with "/" regardless of host -- so the bindir handed in
        -- looks like `C:\...\xim-x-llvm\22.1.8/bin` and cmd lists nothing.
        -- That is how a full LLVM install ended up registering zero programs
        -- on Windows while clang.exe sat on disk the whole time.
        cmd = 'dir /b "' .. bindir:gsub("/", "\\") .. '" 2>nul'
    else
        cmd = 'ls -1 "' .. bindir .. '" 2>/dev/null'
    end
    local f = io.popen(cmd)
    if not f then
        log.error("llvm: cannot list bin dir (io.popen failed): " .. bindir)
        return apps
    end
    for name in f:lines() do
        local clean = name:gsub("[\r\n]+$", "")
        if clean ~= "" then
            local filepath = path.join(bindir, clean)
            if is_registerable_bin(filepath) then
                table.insert(apps, clean)
            end
        end
    end
    f:close()
    table.sort(apps)
    return apps
end

function install()
    local llvmdir = pkginfo.install_file()
        :replace(".tar.xz", "")
        :replace(".tar.gz", "")
        :replace(".zip", "")
    os.tryrm(pkginfo.install_dir())
    os.mv(llvmdir, pkginfo.install_dir())

    if is_image() then
        name_image_tools()
        return true
    end
    if os.host() == "linux" then
        if not __install_linux_cfg() then
            return false
        end
    elseif os.host() == "macosx" then
        __install_macosx_cfg()
    end

    return true
end

-- Locate the glibc payload runtime that this package's own `deps` declare
-- (xim:glibc). Returns lib_dir, loader_path — or nil when absent.
--
-- Resolution goes through pkginfo.dep_install_dir (store scan with
-- namespace matching + xvm fallback) instead of hand-derived directory
-- layout assumptions. The loader NAME is discovered from the payload
-- contents (any `ld-*.so*`), mirroring glibc.lua's `exports.runtime.loader`
-- declaration, so nothing here hardcodes an architecture.
function __find_glibc_runtime()
    -- Namespaced, as declared -- see gcc.lua's copy of this helper and
    -- openxlings/xlings#524. A bare name has no answer under explicit
    -- dependency store roots.
    local glibc_dir = pkginfo.dep_install_dir("xim:glibc")
    if not glibc_dir then return nil, nil end

    for _, libname in ipairs({"lib64", "lib"}) do
        local libdir = path.join(glibc_dir, libname)
        local g = io.popen('ls -1 "' .. libdir .. '" 2>/dev/null')
        if g then
            for line in g:lines() do
                local name = line:gsub("[\r\n]+$", "")
                if name:match("^ld%-") and name:find(".so", 1, true) then
                    g:close()
                    return libdir, path.join(libdir, name)
                end
            end
            g:close()
        end
    end
    return nil, nil
end

-- Locate the linux-headers payload's include dir (this package's own dep).
--
-- The payload marker (include/linux/limits.h) is still required rather than
-- assumed, so a husk cannot pass for a payload. Returns nil when absent;
-- installation rejects that missing dependency before writing compiler cfgs.
--
-- The `scode:linux-headers` fallback that used to follow is gone. It rested
-- on a premise that stopped being true in openxlings/xlings#366:
-- `xim:linux-headers` was a thin delegator whose own store entry could be a
-- metadata-only husk, and is now a self-contained prebuilt that carries the
-- headers itself. The fallback also could not work any more -- `scode:
-- linux-headers` is not declared here, so it has no resolver record, and an
-- undeclared coordinate has no answer under explicit dependency store roots
-- (openxlings/xlings#524). A branch that can only ever evaluate to nil is
-- indistinguishable from one that works, which is how this class of defect
-- survives.
function __find_linux_headers_include()
    local dir = pkginfo.dep_install_dir("xim:linux-headers")
    if dir and os.isfile(path.join(dir, "include", "linux", "limits.h")) then
        return path.join(dir, "include")
    end
    return nil
end

-- Detect the target triple from the payload layout (lib/<triple>).
function __detect_triple(install_dir)
    local f = io.popen('ls -1 "' .. path.join(install_dir, "lib") .. '" 2>/dev/null')
    if f then
        for line in f:lines() do
            local name = line:gsub("[\r\n]+$", "")
            if name:find("-linux-", 1, true) then
                f:close()
                return name
            end
        end
        f:close()
    end
    return nil
end

-- Deterministic, hermetic cfg: generated from the package's OWN deps (the
-- glibc payload), never from whatever environment (subos, host sysroot)
-- happened to exist at install time — the same package version produces the
-- same cfg on every machine, and a human running the bundled clang++
-- directly gets sandbox CRT discovery (-B: Scrt1.o/crti.o/crtn.o — the
-- driver never consults -L for these), the sandbox loader, and bundled
-- libc++. No silent host fallback: without the glibc payload the install
-- fails loudly instead of writing a cfg that links the host's C runtime.
function __install_linux_cfg()
    local install_dir = pkginfo.install_dir()
    local bindir = path.join(install_dir, "bin")

    local glibc_lib, loader = __find_glibc_runtime()
    if not glibc_lib then
        log.error("glibc payload not found (this package's deps declare xim:glibc);"
            .. " refusing to write a host-dependent clang cfg")
        return false
    end

    local common_flags = "-nostdlibinc\n"
        .. "-B" .. glibc_lib .. "\n"
        .. "-L" .. glibc_lib .. "\n"
        .. "-Wl,--dynamic-linker=" .. loader .. "\n"
        .. "-Wl,--enable-new-dtags,-rpath," .. glibc_lib .. "\n"
        .. "-fuse-ld=lld\n"
        .. "--rtlib=compiler-rt\n"
        .. "--unwindlib=libunwind\n"

    -- Header axis (C and C++ drivers alike): the C library and kernel
    -- headers come from the same dep payloads the link axis uses. Without
    -- these a direct `clang hello.c` only works when the HOST happens to
    -- ship /usr/include — i.e. silently non-hermetic, and broken on
    -- header-less machines. Ordering matters for C++: libc++'s headers
    -- must be searched BEFORE the glibc headers (its C-header wrappers
    -- reach libc via #include_next), so these lines are appended AFTER the
    -- libc++ -isystem block below — same ordering mcpp's link model emits.
    local c_hdr_flags = "-isystem "
        .. path.join(path.directory(glibc_lib), "include") .. "\n"
    local linux_inc = __find_linux_headers_include()
    if linux_inc then
        c_hdr_flags = c_hdr_flags .. "-isystem " .. linux_inc .. "\n"
    else
        log.error("linux-headers payload not found (this package's deps declare xim:linux-headers);"
            .. " refusing to write a host-dependent clang cfg")
        return false
    end

    local clang_cfg = common_flags .. c_hdr_flags
    local clangxx_cfg = common_flags
        .. "-nostdinc++\n"
        .. "-stdlib=libc++\n"
        .. "-isystem " .. path.join(install_dir, "include", "c++", "v1") .. "\n"

    local triple = __detect_triple(install_dir)
    if triple then
        local cxxinc_triple = path.join(install_dir, "include", triple, "c++", "v1")
        if os.isdir(cxxinc_triple) then
            clangxx_cfg = clangxx_cfg .. "-isystem " .. cxxinc_triple .. "\n"
        end
    end
    clangxx_cfg = clangxx_cfg .. c_hdr_flags
    if triple then
        local libcxx_dir = path.join(install_dir, "lib", triple)
        clangxx_cfg = clangxx_cfg
            .. "-L" .. libcxx_dir .. "\n"
            .. "-Wl,-rpath," .. libcxx_dir .. "\n"
    end

    local major = pkginfo.version():match("^(%d+)")
    io.writefile(path.join(bindir, "clang.cfg"), clang_cfg)
    io.writefile(path.join(bindir, "clang++.cfg"), clangxx_cfg)
    if major then
        io.writefile(path.join(bindir, "clang-" .. major .. ".cfg"), clang_cfg)
    end
    return true
end

-- Ask `xcrun` for the SDK path `xcode-select` has active. This is the
-- canonical query -- the same one mcpp's own SDK selection uses first
-- (modules/platform/src/macos/macos.cppm, sdk_path()) -- and on a runner
-- that carries an Xcode.app it answers with THAT SDK, not necessarily the
-- Command Line Tools one.
--
-- Checking the fixed CommandLineTools path unconditionally, before asking
-- xcrun, picked a broken SDK on the GitHub xcode-27 image: its .tbd files
-- list an `arm64e.x1` architecture that ld64.lld 22.1.8 cannot parse
-- (upstream support landed in llvm-project#222721, after 22.1.8), so every
-- link against a clang++ built from this cfg failed with
-- "could not load TAPI file ... malformed file" -- even a compile that
-- itself passed a working `-isysroot` on its own command line, because on
-- Darwin `-isysroot` only redirects header search; the linker's syslibroot
-- follows `--sysroot`, which is exactly what this cfg writes.
local function __xcrun_sdk_path()
    local f = io.popen("xcrun --show-sdk-path 2>/dev/null")
    if not f then return nil end
    local out = f:read("*l")
    f:close()
    if out and out ~= "" and os.isdir(out) then
        return out
    end
    return nil
end

function __install_macosx_cfg()
    local cxxinc = path.join(pkginfo.install_dir(), "include", "c++", "v1")
    local sdkroot = nil

    local env_sdkroot = os.getenv("SDKROOT")
    if env_sdkroot and env_sdkroot ~= "" and os.isdir(env_sdkroot) then
        sdkroot = env_sdkroot
    else
        sdkroot = __xcrun_sdk_path()
    end

    if not sdkroot then
        local candidates = {
            "/Library/Developer/CommandLineTools/SDKs/MacOSX.sdk",
            "/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk",
        }
        for _, cand in ipairs(candidates) do
            if os.isdir(cand) then
                sdkroot = cand
                break
            end
        end
    end

    -- Link with the bundled ld64.lld, not Apple's ld.
    --
    -- Handing the link to Apple's ld crashes it outright on 22.1.8:
    --
    --   dyld: Symbol not found: __ZdaPv
    --     Referenced from: .../XcodeDefault.xctoolchain/usr/bin/ld
    --     Expected in:     .../xim-x-llvm/22.1.8/lib/libc++.1.0.dylib
    --
    -- The driver puts this toolchain's lib dir on DYLD_LIBRARY_PATH when it
    -- spawns the linker, so ld can pick up libLTO from the toolchain. dyld
    -- overrides by LEAF NAME, so ld's own dependency on
    -- /usr/lib/libc++.1.dylib is then satisfied by OUR libc++.1.dylib -- and
    -- libc++ 22 no longer exports operator delete[], which Apple's ld needs.
    -- The slim build does not even ship libLTO.dylib, so nothing is gained in
    -- exchange.
    --
    -- 20.1.7 is poisoned exactly the same way and survives only because
    -- libc++ 20 still happened to export what ld wanted; this is a latent
    -- failure there, not a 22-only bug. Using our own linker removes the
    -- host-toolchain coupling entirely, which is what a "self-contained
    -- toolchain" was supposed to mean.
    local usr_lld = "-fuse-ld=lld\n"

    local clang_cfg = usr_lld
    local clangxx_cfg = usr_lld .. "-isystem" .. cxxinc .. "\n"

    if sdkroot and sdkroot ~= "" then
        clang_cfg = "--sysroot=" .. sdkroot .. "\n" .. clang_cfg
        clangxx_cfg = "--sysroot=" .. sdkroot .. "\n" .. clangxx_cfg
    else
        log.warn("macOS SDK path not detected; clang may need manual --sysroot")
    end

    -- clang reads <invoked-name>.cfg, so the versioned driver needs its own
    -- copy. The major version has to come from pkginfo: hardcoding "clang-20"
    -- put a clang-20.cfg inside the 22.1.8 install (where the driver is
    -- clang-22), so the sysroot silently did not apply to it.
    local major = pkginfo.version():match("^(%d+)") or ""
    io.writefile(path.join(pkginfo.install_dir(), "bin", "clang.cfg"), clang_cfg)
    if major ~= "" then
        io.writefile(path.join(pkginfo.install_dir(), "bin", "clang-" .. major .. ".cfg"), clang_cfg)
    end
    io.writefile(path.join(pkginfo.install_dir(), "bin", "clang++.cfg"), clangxx_cfg)
end

function config()
    local bindir = path.join(pkginfo.install_dir(), "bin")
    local binding = package.name .. "@" .. pkginfo.version()
    if is_image() then
        xvm.add(package.name)
        for _, tool in ipairs(image_tools) do
            xvm.add(tool, { file = "bin/llvm", format = "ok", binding = binding })
        end
        return true
    end
    local related_apps = collect_bin_apps(bindir)

    -- A compiler toolchain that registers no programs is never correct, so
    -- fail instead of reporting a successful install of nothing. Without this
    -- the Windows listing bug above produced `✓ 1 package(s) installed`
    -- followed by `xlings: 'clang' is not installed`, with no error in between.
    if #related_apps == 0 then
        log.error("llvm: no registerable programs found in " .. bindir)
        return false
    end

    xvm.add(package.name)

    for _, app in ipairs(related_apps) do
        -- The registered NAME must not carry the extension: users type
        -- `clang`, and `xlings use` looks the target up by that name.
        -- collect_bin_apps returns real filenames, which on Windows means
        -- `clang.exe` -- registering that verbatim produced a target called
        -- "clang.exe" and left `clang --version` reporting
        -- "'clang' is not installed". The alias carries the filename, exactly
        -- as the hand-written alias_apps_windows table above already does.
        local target, alias = program_target_name(app)
        xvm.add(target, {
            bindir = bindir,
            alias = alias,
            binding = binding,
        })
    end

    local aliases = alias_apps
    if os.host() == "windows" then
        aliases = alias_apps_windows
    end

    local alias_hits = 0
    for _, app in ipairs(aliases) do
        if os.isfile(path.join(bindir, app.alias)) then
            alias_hits = alias_hits + 1
            xvm.add(app.name, {
                bindir = bindir,
                alias = app.alias,
                binding = binding,
            })
        else
            log.warn("skip xvm add alias (not found): " .. app.name .. " -> " .. app.alias)
        end
    end

    -- Every alias missing is not a partial result, it is the wrong payload.
    -- This is the complement of the `#related_apps == 0` gate above: that one
    -- catches "no programs at all", this one catches "programs, but not the
    -- ones this platform's alias table names" -- the exact shape a Windows
    -- payload takes on Linux, which printed six warnings and reported
    -- success.
    if #aliases > 0 and alias_hits == 0 then
        log.error("llvm: none of the " .. #aliases
                  .. " expected tools were found in " .. bindir)
        log.error("  the payload does not look like an llvm build for this platform")
        return false
    end

    -- Register libc++ shared libraries for xvm
    if os.host() == "linux" then
        if not __config_linux_libs() then return false end
    end

    return true
end

function __config_linux_libs()
    local triple = __detect_triple(pkginfo.install_dir())
    if not triple then
        log.error("llvm: libc++ target directory not found in the payload")
        return false
    end
    local libcxx_dir = path.join(pkginfo.install_dir(), "lib", triple)
    local binding = package.name .. "@" .. pkginfo.version()

    local libs = {
        "libc++.so", "libc++.so.1",
        "libc++abi.so", "libc++abi.so.1",
        "libunwind.so", "libunwind.so.1",
        "libatomic.so", "libatomic.so.1",
    }

    for _, lib in ipairs(libs) do
        local libpath = path.join(libcxx_dir, lib)
        if os.isfile(libpath) then
            xvm.add(lib, {
                type = "lib",
                bindir = libcxx_dir,
                filename = lib,
                alias = lib,
                binding = binding,
            })
        end
    end
    return true
end

function uninstall()
    local bindir = path.join(pkginfo.install_dir(), "bin")
    if is_image() then
        for _, tool in ipairs(image_tools) do xvm.remove(tool) end
        xvm.remove(package.name)
        return true
    end
    local related_apps = collect_bin_apps(bindir)

    xvm.remove(package.name)

    for _, app in ipairs(related_apps) do
        -- Must strip exactly as config() did, or removal asks for a target
        -- name ("clang.exe") that was never registered and silently removes
        -- nothing, leaving the real shim behind.
        local target = program_target_name(app)
        xvm.remove(target)
    end

    local aliases = alias_apps
    if os.host() == "windows" then
        aliases = alias_apps_windows
    end

    for _, app in ipairs(aliases) do
        xvm.remove(app.name)
    end

    if os.host() == "linux" then
        local libs = {
            "libc++.so", "libc++.so.1",
            "libc++abi.so", "libc++abi.so.1",
            "libunwind.so", "libunwind.so.1",
            "libatomic.so", "libatomic.so.1",
        }
        for _, lib in ipairs(libs) do
            xvm.remove(lib)
        end
    end

    return true
end
