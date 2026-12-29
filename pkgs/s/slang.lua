package = {
    spec = "2",
    homepage = "https://shader-slang.org",

    name = "slang",
    description = "Slang shading language compiler — HLSL-like source to SPIR-V / DXIL / Metal / WGSL",

    maintainers = {"https://github.com/shader-slang/slang/graphs/contributors"},
    licenses = {"Apache-2.0 WITH LLVM-exception"},
    repo = "https://github.com/shader-slang/slang",
    docs = "https://shader-slang.org/slang/user-guide/",

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"graphics", "shader", "compiler"},
    keywords = {"slang", "slangc", "shader", "spirv", "hlsl", "vulkan", "dxil", "metal", "wgsl"},

    -- slangc  — the shader compiler (the reason most people install this)
    -- slangd  — the language server (editor integration)
    -- slangi  — the interpreter
    -- slang   — the reflection/introspection driver
    programs = {"slangc", "slangd", "slangi", "slang"},
    xvm_enable = true,

    -- Upstream ships prebuilt archives for every platform/arch pair under a
    -- regular naming scheme, so one template per platform covers everything.
    -- Two irregularities are handled by platform-scope `source` overrides
    -- rather than by an `arch_alias`:
    --   * the release TAG carries a `v` prefix (`v2026.14.1`) while the FILE
    --     name does not (`slang-2026.14.1-...`);
    --   * xlings spells macOS `macosx`, upstream spells it `macos`.
    -- `${ext}` already resolves to `zip` on windows and `tar.gz` elsewhere,
    -- which matches upstream exactly.
    extensions = {
        autoupdate = {
            source = "https://github.com/shader-slang/slang/releases",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            x86_64 = "https://github.com/shader-slang/slang/releases/download/v${version}/slang-${version}-linux-x86_64.tar.gz",
                            aarch64 = "https://github.com/shader-slang/slang/releases/download/v${version}/slang-${version}-linux-aarch64.tar.gz",
                        },
                        macosx = {
                            aarch64 = "https://github.com/shader-slang/slang/releases/download/v${version}/slang-${version}-macos-aarch64.tar.gz",
                            x86_64 = "https://github.com/shader-slang/slang/releases/download/v${version}/slang-${version}-macos-x86_64.tar.gz",
                        },
                        windows = {
                            x86_64 = "https://github.com/shader-slang/slang/releases/download/v${version}/slang-${version}-windows-x86_64.zip",
                            aarch64 = "https://github.com/shader-slang/slang/releases/download/v${version}/slang-${version}-windows-aarch64.zip",
                        },
                    },
                    required = true,
                },
            },
        },
    },

    xpm = {
        linux = {
            -- The Linux archives are dynamically linked against glibc and
            -- libstdc++: `bin/slangc` carries DT_NEEDED on libm/libdl/libpthread
            -- /libc (glibc) and libstdc++/libgcc_s (gcc-runtime). Declaring
            -- glibc is also what moves PT_INTERP into the xlings sandbox, and
            -- once the interpreter moves there is no host fallback — so
            -- gcc-runtime is not an optional extra, it is the rest of the
            -- closure.
            --
            -- zlib and libX11 are NOT optional extras either -- they are the
            -- rest of the DT_NEEDED closure, measured over every ELF in the
            -- payload rather than assumed:
            --
            --   libz.so.1    <- lib/libslang-llvm.so   (the LLVM downstream)
            --   libX11.so.6  <- lib/libgfx.so.*        (slang's graphics layer)
            --
            -- libgfx is a leaf here (nothing in bin/ links it), but it is not
            -- dropped from the payload: it is what upstream ships, and a
            -- consumer that links or dlopens it has to find libX11 or it fails
            -- to load. Behind our loader there is no host fallback.
            deps = { "xim:glibc@>=2.38", "xim:gcc-runtime@>=13",
                     "xim:zlib@>=1.3", "xim:libX11@>=1.8" },
            source = "https://github.com/shader-slang/slang/releases/download/v${version}/slang-${version}-linux-${arch}.${ext}",
            ["latest"] = { ref = "2026.22.1" },
            ["2026.14.1"] = {
                -- floor: a payload of revision 0 can hold the `lib/` of a package installed before it.
                revision = 1,
                floor = 1,
                sha256 = {
                    x86_64  = "21f2d7847385a770e569fb61b1507a7794d742d97850bce0432bff0032ca005f",
                    aarch64 = "438325c6529ba658f571614d9d551cdff09e730836d29c26c290afc8ed996985",
                },
            },
            ["2026.20"] = {
                revision = 1,
                floor = 1,
                x86_64 = {
                    url = "https://github.com/shader-slang/slang/releases/download/v2026.20/slang-2026.20-linux-x86_64.tar.gz",
                    sha256 = "e863e568c204810d6e8bc31852f056aef6763c55ea9925db2db7affa060347c9",
                },
                aarch64 = {
                    url = "https://github.com/shader-slang/slang/releases/download/v2026.20/slang-2026.20-linux-aarch64.tar.gz",
                    sha256 = "b0345743e2153d8c2bd33f56fb5696bcef63fc03513f054a1ae1b8d3dd0152a9",
                },
            },
            ["2026.22"] = {
                revision = 1,
                floor = 1,
                x86_64 = {
                    url = "https://github.com/shader-slang/slang/releases/download/v2026.22/slang-2026.22-linux-x86_64.tar.gz",
                    sha256 = "a877b75c6ec515f5d8bf66ea4bae4f0a5ba85050b9540c2046670285808347e6",
                },
                aarch64 = {
                    url = "https://github.com/shader-slang/slang/releases/download/v2026.22/slang-2026.22-linux-aarch64.tar.gz",
                    sha256 = "b7d03e99de10caff973d45439159300d569d4220d2364eec34ffa7ef2a5baddd",
                },
            },
            ["2026.22.1"] = {
                x86_64 = {
                    url = "https://github.com/shader-slang/slang/releases/download/v2026.22.1/slang-2026.22.1-linux-x86_64.tar.gz",
                    sha256 = "37156099ebaabf62cd92522eba55eb93b8663e65ea3be618ce015d9a8edda6bc",
                },
                aarch64 = {
                    url = "https://github.com/shader-slang/slang/releases/download/v2026.22.1/slang-2026.22.1-linux-aarch64.tar.gz",
                    sha256 = "24b98d0bed7a4d9946dc78f5f0b19c2baaf013d3d2c05115894f161dab124266",
                },
            },
        },
        macosx = {
            source = "https://github.com/shader-slang/slang/releases/download/v${version}/slang-${version}-macos-${arch}.${ext}",
            ["latest"] = { ref = "2026.22.1" },
            ["2026.14.1"] = {
                revision = 1,
                floor = 1,
                sha256 = {
                    aarch64 = "92da7ab6226dd951037cd85397f830ae78fe40fbbb8928882e0b2654e468fdd4",
                    x86_64  = "adc5e179f5584ca572293e93612df9f0b6be8a46dcb53622238efc7a62b1da2f",
                },
            },
            ["2026.20"] = {
                revision = 1,
                floor = 1,
                aarch64 = {
                    url = "https://github.com/shader-slang/slang/releases/download/v2026.20/slang-2026.20-macos-aarch64.tar.gz",
                    sha256 = "07fa8833fdbb343c3674c84fdd885910f495f3daaaa0c732b32980151e8b58c4",
                },
                x86_64 = {
                    url = "https://github.com/shader-slang/slang/releases/download/v2026.20/slang-2026.20-macos-x86_64.tar.gz",
                    sha256 = "b4f01f615dc625f60c593d7d0a4bbd38e05dfa2a34bfd3973017c309d866feaa",
                },
            },
            ["2026.22"] = {
                revision = 1,
                floor = 1,
                aarch64 = {
                    url = "https://github.com/shader-slang/slang/releases/download/v2026.22/slang-2026.22-macos-aarch64.tar.gz",
                    sha256 = "885b5bd9a79a1ae81fdb92212f5f7c785001f870d45c39f9bb5df01339db3fea",
                },
                x86_64 = {
                    url = "https://github.com/shader-slang/slang/releases/download/v2026.22/slang-2026.22-macos-x86_64.tar.gz",
                    sha256 = "baad48f7432c1826a84a396d9bd6a2ebc3c9ceb395a187baad49d29066fbcd02",
                },
            },
            ["2026.22.1"] = {
                aarch64 = {
                    url = "https://github.com/shader-slang/slang/releases/download/v2026.22.1/slang-2026.22.1-macos-aarch64.tar.gz",
                    sha256 = "1d5370a07be409b94685ea4bd84b7bd191313a6b1fae8795f451009bc0dc3fd7",
                },
                x86_64 = {
                    url = "https://github.com/shader-slang/slang/releases/download/v2026.22.1/slang-2026.22.1-macos-x86_64.tar.gz",
                    sha256 = "4288c32f577d2444b211f6d40f490bfe73276c48ffc5bb8ce90e4ff29b209d2b",
                },
            },
        },
        windows = {
            source = "https://github.com/shader-slang/slang/releases/download/v${version}/slang-${version}-windows-${arch}.${ext}",
            ["latest"] = { ref = "2026.22.1" },
            ["2026.14.1"] = {
                revision = 1,
                floor = 1,
                sha256 = {
                    x86_64  = "5ed0a59d650a0af0aca45d5db4e083b3d8fb5cea05748747dd95dfbe9c580658",
                    aarch64 = "5067047bb35ae5675b06a3467d0b302d9816727450a803cb3770660bef684f37",
                },
            },
            ["2026.20"] = {
                revision = 1,
                floor = 1,
                x86_64 = {
                    url = "https://github.com/shader-slang/slang/releases/download/v2026.20/slang-2026.20-windows-x86_64.zip",
                    sha256 = "e6dd32bbddf1720ebb4e679d55e9635ce792865a5bd84f3d2cd9af28647c0174",
                },
                aarch64 = {
                    url = "https://github.com/shader-slang/slang/releases/download/v2026.20/slang-2026.20-windows-aarch64.zip",
                    sha256 = "4f18a7e76a59969bc9bf6ea596bd9e496a3c689af173990ae028b18f03e1ac1a",
                },
            },
            ["2026.22"] = {
                revision = 1,
                floor = 1,
                x86_64 = {
                    url = "https://github.com/shader-slang/slang/releases/download/v2026.22/slang-2026.22-windows-x86_64.zip",
                    sha256 = "dd0c4a86bd44cdb7e9cf712af0c8ebf2fff1bba19fa5e3c128ff87384e8ff17b",
                },
                aarch64 = {
                    url = "https://github.com/shader-slang/slang/releases/download/v2026.22/slang-2026.22-windows-aarch64.zip",
                    sha256 = "3b74b69e1924d359d3626949b3cde0f6e65068a7b5eb2457e83a351697fe4e71",
                },
            },
            ["2026.22.1"] = {
                x86_64 = {
                    url = "https://github.com/shader-slang/slang/releases/download/v2026.22.1/slang-2026.22.1-windows-x86_64.zip",
                    sha256 = "e72344f7b0323cec8b039c534caaf4680e7ba629489fc796ea4c7f7adb7deb68",
                },
                aarch64 = {
                    url = "https://github.com/shader-slang/slang/releases/download/v2026.22.1/slang-2026.22.1-windows-aarch64.zip",
                    sha256 = "7c50b36af8428533f524604d10cf84936dbd94d8536940d0611cb754ad4bea7c",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.libxpkg.system")
import("xim.pkgindex.winpath")

-- The upstream archive extracts FLAT — `bin/`, `include/`, `lib/`, `share/`,
-- `docs/`, `LICENSE` at top level with no `slang-<ver>-<os>-<arch>/` wrapper —
-- so the stock `os.mv(<archive-basename>, install_dir)` idiom finds nothing.
--
-- Rather than mirroring a repackaged tarball (patchelf.lua's route), the payload
-- root is located BY CONTENT: `bin/slangc*` is the marker. That covers both
-- shapes without guessing, so if upstream ever adds a top-level directory this
-- recipe keeps working unchanged.
local function payload_root()
    local named = pkginfo.install_file()
        :replace(".tar.gz", "")
        :replace(".zip", "")
    if os.isdir(named) then
        return named
    end

    -- Flat archive: the contents landed beside the downloaded file.
    local base = path.directory(pkginfo.install_file())
    local exe  = is_host("windows") and "slangc.exe" or "slangc"
    if os.isfile(path.join(base, "bin", exe)) then
        return base
    end

    -- Defensive: the extraction directory can be shared, so also look one level
    -- down for whichever sibling actually carries bin/slangc.
    for _, d in ipairs(os.dirs(path.join(base, "*"))) do
        if os.isfile(path.join(d, "bin", exe)) then
            return d
        end
    end

    raise("cannot find the slang payload under '" .. base
          .. "': no directory contains bin/" .. exe)
end

function install()
    local src = payload_root()
    local dir = pkginfo.install_dir()
    os.tryrm(dir)

    if src == path.directory(pkginfo.install_file()) then
        -- Flat: the archive is extracted again, into the payload alone. The
        -- directory xlings extracted it into is shared with every other flat
        -- archive, so its `lib/` is a merge: moving it took ollama's
        -- `lib/ollama/` (libggml-cuda.so and the rest) into slang's payload
        -- whenever ollama had been installed first.
        -- r1: the payload is exactly the archive (it gains third-party-notices).
        os.mkdir(dir)
        if is_host("windows") then
            -- The zip is read by Windows' own bsdtar, named by path: a bare
            -- `tar` is whichever one PATH finds first, and under bash (as the
            -- candidate CI step runs) that can be Git for Windows' GNU tar,
            -- which does not read zip. The line starts with the unquoted
            -- tar.exe path, as a Windows line must (see dsh.lua).
            local sysroot = winpath.native(os.getenv("SystemRoot") or "C:\\Windows"):gsub("\\+$", "")
            local systar = sysroot .. "\\System32\\tar.exe"
            -- exec-quoting-ok: the first token is the system's tar.exe, which cmd.exe must see unquoted
            system.exec(string.format('%s -xf "%s" -C "%s"', systar,
                                      winpath.native(pkginfo.install_file()), winpath.native(dir)))
        else
            system.exec(string.format([[tar -xf "%s" -C "%s"]],
                                      pkginfo.install_file(), dir))
        end
    else
        os.mv(src, dir)
    end

    -- Assert the payload is what the `programs` list promises. A silently
    -- half-extracted archive would otherwise register shims for binaries that
    -- do not exist, and the failure would surface much later as "command not
    -- found" with no hint about which package is at fault.
    local exe = is_host("windows") and ".exe" or ""
    for _, prog in ipairs({"slangc", "slangd"}) do
        if not os.isfile(path.join(dir, "bin", prog .. exe)) then
            raise("slang payload is missing bin/" .. prog .. exe)
        end
    end

    return true
end

function config()
    local bindir = path.join(pkginfo.install_dir(), "bin")
    xvm.add("slangc", { bindir = bindir })
    xvm.add("slangd", { bindir = bindir })
    xvm.add("slangi", { bindir = bindir })
    xvm.add("slang",  { bindir = bindir })
    return true
end

function uninstall()
    xvm.remove("slangc")
    xvm.remove("slangd")
    xvm.remove("slangi")
    xvm.remove("slang")
    return true
end
