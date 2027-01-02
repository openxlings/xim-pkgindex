package = {
    spec = "2",
    homepage = "https://github.com/espressif/qemu",

    name = "qemu-riscv-esp",
    description = "Espressif's QEMU for its RISC-V chips (qemu-system-riscv32, with the ESP32-C3 machine)",

    maintainers = {"https://github.com/espressif/qemu/graphs/contributors"},
    licenses = {"GPL-2.0-only"},
    repo = "https://github.com/espressif/qemu",
    docs = "https://github.com/espressif/esp-toolchain-docs/tree/main/qemu",

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"emulator", "embedded", "riscv"},
    keywords = {"qemu", "riscv32", "esp32c3", "espressif", "emulator", "baremetal", "firmware"},

    -- `xim:qemu-riscv` registers `qemu-system-riscv32` too, so this one states
    -- the flavor `esp`: its version is `<version>-esp`. Installed where
    -- qemu-riscv holds the name, it leaves it there, and `xlings use
    -- qemu-system-riscv32 <version>-esp` selects this one; installed first, it
    -- holds the name until `use` moves it.
    programs = {"qemu-system-riscv32"},
    xvm_enable = true,

    -- CN is the same bytes on GitCode; the release there holds upstream's source
    -- archive too, the licence being GPL.
    --
    -- The version is upstream's release `esp-develop-9.2.2-20261109`: QEMU
    -- 9.2.2, and the date as a prerelease part, which orders the releases.
    --
    -- No macOS: upstream's macOS builds load pixman, libgcrypt and sdl2-compat
    -- from Homebrew's directories. No win32-arm64 asset.
    xpm = {
        linux = {
            -- DT_NEEDED (readelf -d), glibc's own libraries apart: libpixman-1,
            -- libgcrypt.so.20, libz, libSDL2-2.0, libslirp.so.0. All are needed
            -- to start, with or without a window or a network.
            deps = {
                "xim:glibc",
                "xim:pixman",
                "xim:libgcrypt",
                "xim:zlib",
                "xim:sdl2@>=2.30",
                "xim:libslirp@>=4.9",
            },
            source = {
                GLOBAL = "https://github.com/espressif/qemu/releases/download/esp-develop-9.2.2-20261109/qemu-riscv32-softmmu-esp_develop_9.2.2_20261109-${arch_alias}-linux-gnu.tar.xz",
                CN = "https://gitcode.com/xlings-res-3/qemu-riscv-esp/releases/download/${version}/qemu-riscv32-softmmu-esp_develop_9.2.2_20261109-${arch_alias}-linux-gnu.tar.xz",
            },
            ["latest"] = { ref = "9.2.2-2026.11.09" },
            ["9.2.2-2026.11.09"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "aarch64" },
                sha256 = {
                    x86_64  = "afa59465495295b8aa4f804768983fa30b0bbf33d0f68a047f9caa436b9164c0",
                    aarch64 = "4038e03d6e312b2372106516855a2c72eda02b49f6480917c55e56e04d958781",
                },
            },
        },
        windows = {
            -- The executable imports Windows' own DLLs only.
            ["latest"] = { ref = "9.2.2-2026.11.09" },
            ["9.2.2-2026.11.09"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/espressif/qemu/releases/download/esp-develop-9.2.2-20261109/qemu-riscv32-softmmu-esp_develop_9.2.2_20261109-x86_64-w64-mingw32.tar.xz",
                        CN = "https://gitcode.com/xlings-res-3/qemu-riscv-esp/releases/download/9.2.2-2026.11.09/qemu-riscv32-softmmu-esp_develop_9.2.2_20261109-x86_64-w64-mingw32.tar.xz",
                    },
                    sha256 = "2ad104a99f4db4ec16faf016910562738522b0b63d9ab485358e8f6f95604708",
                },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")
import("xim.pkgindex.sysroot")

local PROGRAM = "qemu-system-riscv32"
local FLAVOR = "esp"

function install()
    -- Both of upstream's Espressif archives have the top directory `qemu/`.
    local root = path.join(path.directory(tostring(pkginfo.install_file())), "qemu")
    local exe = is_host("windows") and ".exe" or ""
    if not fs.is_file(path.join(root, "bin", PROGRAM .. exe)) then
        raise("qemu-riscv-esp: no bin/" .. PROGRAM .. exe .. " under " .. root)
    end

    -- The tree stays whole: qemu finds share/qemu, with the chips' ROM images,
    -- relative to the executable.
    fs.remove(pkginfo.install_dir())
    fs.move(root, pkginfo.install_dir())
    -- The archive carries libfdt's static library, whose pkg-config file names
    -- the machine that built it.
    for _, rel in ipairs({ "lib/x86_64-linux-gnu/pkgconfig", "lib/aarch64-linux-gnu/pkgconfig",
                           "lib/pkgconfig" }) do
        sysroot.relocate_pkgconfig(pkginfo.install_dir(), rel)
    end
    payload.require({ "bin/" .. PROGRAM .. exe, "share/qemu/esp32c3-rom.bin" })
    return true
end

function config()
    xvm.add(package.name, { type = "group" })
    -- Bound to nothing: a program bound to the package's release becomes active
    -- with it, and this one would then take the name from `xim:qemu-riscv`.
    xvm.add(PROGRAM, { bindir = path.join(pkginfo.install_dir(), "bin"), flavor = FLAVOR })
    return true
end

function uninstall()
    xvm.remove(PROGRAM, { flavor = FLAVOR })
    xvm.remove(package.name)
    return true
end
