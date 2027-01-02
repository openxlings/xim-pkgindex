package = {
    spec = "2",
    homepage = "https://github.com/espressif/qemu",

    name = "qemu-xtensa-esp",
    description = "Espressif's QEMU for its Xtensa chips (qemu-system-xtensa, with the ESP32 and ESP32-S3 machines)",

    maintainers = {"https://github.com/espressif/qemu/graphs/contributors"},
    licenses = {"GPL-2.0-only"},
    repo = "https://github.com/espressif/qemu",
    docs = "https://github.com/espressif/esp-toolchain-docs/tree/main/qemu",

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"emulator", "embedded", "xtensa"},
    keywords = {"qemu", "xtensa", "esp32", "esp32s3", "espressif", "emulator", "baremetal", "firmware"},

    programs = {"qemu-system-xtensa"},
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
                GLOBAL = "https://github.com/espressif/qemu/releases/download/esp-develop-9.2.2-20261109/qemu-xtensa-softmmu-esp_develop_9.2.2_20261109-${arch_alias}-linux-gnu.tar.xz",
                CN = "https://gitcode.com/xlings-res-4/qemu-xtensa-esp/releases/download/${version}/qemu-xtensa-softmmu-esp_develop_9.2.2_20261109-${arch_alias}-linux-gnu.tar.xz",
            },
            ["latest"] = { ref = "9.2.2-2026.11.09" },
            ["9.2.2-2026.11.09"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "aarch64" },
                sha256 = {
                    x86_64  = "fbc3bffa9fa71192847969a627a584aabe2e86d85bed4902a096ff06c2b8a815",
                    aarch64 = "dad4a8f44b5649b1f110963d479a77edb0ad2484cde79403e3a19c50efdd5281",
                },
            },
        },
        windows = {
            -- The executable imports Windows' own DLLs only.
            ["latest"] = { ref = "9.2.2-2026.11.09" },
            ["9.2.2-2026.11.09"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/espressif/qemu/releases/download/esp-develop-9.2.2-20261109/qemu-xtensa-softmmu-esp_develop_9.2.2_20261109-x86_64-w64-mingw32.tar.xz",
                        CN = "https://gitcode.com/xlings-res-4/qemu-xtensa-esp/releases/download/9.2.2-2026.11.09/qemu-xtensa-softmmu-esp_develop_9.2.2_20261109-x86_64-w64-mingw32.tar.xz",
                    },
                    sha256 = "1ffa852b5f80ac6d51cdfac463658323c27a22b94c0d7e74b58065b00b2bf25f",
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

local PROGRAM = "qemu-system-xtensa"

function install()
    -- Both of upstream's Espressif archives have the top directory `qemu/`.
    local root = path.join(path.directory(tostring(pkginfo.install_file())), "qemu")
    local exe = is_host("windows") and ".exe" or ""
    if not fs.is_file(path.join(root, "bin", PROGRAM .. exe)) then
        raise("qemu-xtensa-esp: no bin/" .. PROGRAM .. exe .. " under " .. root)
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
    payload.require({ "bin/" .. PROGRAM .. exe, "share/qemu/esp32-v3-rom.bin", "share/qemu/esp32s3_rev0_rom.bin" })
    return true
end

function config()
    local release = package.name .. "@" .. pkginfo.version()
    xvm.add(package.name, { type = "group" })
    xvm.add(PROGRAM, { bindir = path.join(pkginfo.install_dir(), "bin"), binding = release })
    return true
end

function uninstall()
    xvm.remove(PROGRAM)
    xvm.remove(package.name)
    return true
end
