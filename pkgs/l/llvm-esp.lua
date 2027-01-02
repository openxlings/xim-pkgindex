package = {
    spec = "2",
    homepage = "https://github.com/espressif/llvm-project",

    name = "llvm-esp",
    description = "Espressif's clang and lld for its Xtensa and RISC-V chips, with their bare-metal C and C++ libraries",

    maintainers = {"https://github.com/espressif/llvm-project/graphs/contributors"},
    licenses = {"Apache-2.0 WITH LLVM-exception"},
    repo = "https://github.com/espressif/llvm-project",
    docs = "https://github.com/espressif/esp-llvm-embedded-toolchain",

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"compiler", "toolchain", "llvm", "embedded"},
    keywords = {"llvm", "clang", "lld", "xtensa", "esp32", "esp32s3", "riscv32", "espressif",
                "baremetal", "cross"},

    -- The names are those `xim:llvm` registers, so each is stated with the
    -- flavor `esp` (`<version>-esp`) and bound to no release: installed where
    -- another package holds `clang`, it stays there, and `xlings use clang
    -- <version>-esp` selects this one. The payload's bin/ has more programs,
    -- among them the `<chip>-elf-clang-{ld,as,objcopy,objdump}` wrappers.
    programs = {"clang", "clang++", "lld", "ld.lld", "llvm-ar", "llvm-ranlib", "llvm-nm",
                "llvm-objcopy", "llvm-objdump", "llvm-strip", "llvm-readelf", "llvm-size"},
    xvm_enable = true,

    -- The archive is upstream's, as it is. The version is upstream's release
    -- `esp-22.1.4_20260825`: LLVM 22.1.4, and the date as a prerelease part,
    -- which orders the releases.
    --
    -- The libraries are under lib/clang-runtimes, one directory for each
    -- combination of chip or instruction set, and clang picks one from the
    -- target flags (lib/clang-runtimes/multilib.yaml). The payload carries no
    -- clang-scan-deps.
    xpm = {
        linux = {
            -- DT_NEEDED (readelf -d) of clang, lld and the binary tools,
            -- glibc's own libraries apart: libstdc++.so.6, libgcc_s.so.1 and
            -- libz.so.1.
            deps = { "xim:glibc", "xim:gcc-runtime", "xim:zlib" },
            source = {
                GLOBAL = "https://github.com/espressif/llvm-project/releases/download/esp-22.1.4_20260825/clang-esp-22.1.4_20260825-${arch_alias}.tar.xz",
                CN = "https://gitcode.com/xlings-res-2/llvm-esp/releases/download/${version}/clang-esp-22.1.4_20260825-${arch_alias}.tar.xz",
            },
            ["latest"] = { ref = "22.1.4-2026.08.25" },
            ["22.1.4-2026.08.25"] = {
                arch_alias = { x86_64 = "x86_64-linux-gnu", aarch64 = "aarch64-linux-gnu" },
                sha256 = {
                    x86_64  = "4700ed4eb331d70d2e8b0846a233b299f43f958d2ab824ce886764d8bd6eb0a1",
                    aarch64 = "f194646d7bda2ddcdb2e016421a34177bf0eb115b5379256f4f3aa01f623cdf7",
                },
                revision = 1,
                floor = 0,
            },
        },
        macosx = {
            source = {
                GLOBAL = "https://github.com/espressif/llvm-project/releases/download/esp-22.1.4_20260825/clang-esp-22.1.4_20260825-${arch_alias}.tar.xz",
                CN = "https://gitcode.com/xlings-res-2/llvm-esp/releases/download/${version}/clang-esp-22.1.4_20260825-${arch_alias}.tar.xz",
            },
            ["latest"] = { ref = "22.1.4-2026.08.25" },
            ["22.1.4-2026.08.25"] = {
                arch_alias = { x86_64 = "x86_64-apple-darwin", aarch64 = "aarch64-apple-darwin" },
                sha256 = {
                    x86_64  = "1fc6fc8a2e4024dab9c08d9ad6a86bc1595e517d8a51574cccf5208749698cf1",
                    aarch64 = "2644010ec3da4a2db653dda99260c2a39d93625452e3bfb9e9b26c035b23e43c",
                },
                revision = 1,
                floor = 0,
            },
        },
        windows = {
            ["latest"] = { ref = "22.1.4-2026.08.25" },
            ["22.1.4-2026.08.25"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/espressif/llvm-project/releases/download/esp-22.1.4_20260825/clang-esp-22.1.4_20260825-x86_64-w64-mingw32.tar.xz",
                        CN = "https://gitcode.com/xlings-res-2/llvm-esp/releases/download/22.1.4-2026.08.25/clang-esp-22.1.4_20260825-x86_64-w64-mingw32.tar.xz",
                    },
                    sha256 = "c0f6ac1109273f6634ba5d067c993ab4589e94efe2e080b40f60662afa7bf9f9",
                },
                revision = 1,
                floor = 0,
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local FLAVOR = "esp"

local function exe(name)
    return is_host("windows") and name .. ".exe" or name
end

-- `.mcpp-toolchain.json` (schema 2): mcpp takes this package as a toolchain,
-- `xim:llvm-esp@<version>`. The drivers and tools are where mcpp looks for an
-- llvm tree, in bin/, so the family is all there is to state.
local function write_mcpp_descriptor(dir)
    io.writefile(path.join(dir, ".mcpp-toolchain.json"),
                 '{ "schema": 2, "family": "llvm" }\n')
end

function install()
    local dir = pkginfo.install_dir()
    -- The archive's top directory is `esp-clang/`.
    local root = path.join(path.directory(tostring(pkginfo.install_file())), "esp-clang")
    if not fs.is_file(path.join(root, "bin", exe("clang++"))) then
        raise("llvm-esp: no bin/" .. exe("clang++") .. " under " .. root)
    end

    fs.remove(dir)
    fs.move(root, dir)
    write_mcpp_descriptor(dir)

    local required = { "lib/clang-runtimes/multilib.yaml", ".mcpp-toolchain.json" }
    for _, name in ipairs(package.programs) do
        required[#required + 1] = "bin/" .. exe(name)
    end
    payload.require(required)
    return true
end

function config()
    local bindir = path.join(pkginfo.install_dir(), "bin")
    xvm.add(package.name, { type = "group" })
    for _, name in ipairs(package.programs) do
        -- `alias` names the file on Windows, where `ld.lld` alone would read
        -- as a file with the extension `.lld`.
        xvm.add(name, { bindir = bindir, flavor = FLAVOR, alias = is_host("windows") and exe(name) or nil })
    end
    return true
end

function uninstall()
    for _, name in ipairs(package.programs) do
        xvm.remove(name, { flavor = FLAVOR })
    end
    xvm.remove(package.name)
    return true
end
