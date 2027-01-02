# qemu-xtensa-esp

Espressif's QEMU fork; command `qemu-system-xtensa`, with machines for ESP32 and ESP32-S3. Status: stable.

- Upstream: https://github.com/espressif/qemu (GPL-2.0)
- Namespace: `xim`
- Platforms: linux x86_64/aarch64, windows x86_64. Not macOS: upstream's builds load pixman,
  libgcrypt and sdl2-compat from Homebrew's directories. No win32-arm64 asset.
- Version: `9.2.2-2026.11.09` for the release `esp-develop-9.2.2-20261109`.

## Source

- Tier: upstream release, as published
- GLOBAL: `https://github.com/espressif/qemu/releases/download/esp-develop-<v>-<date>/qemu-xtensa-softmmu-esp_develop_<v>_<date>-<target>.tar.xz`
- CN: `https://gitcode.com/xlings-res-4/qemu-xtensa-esp/releases/download/<version>/<the same file name>` (a GitCode shard org: `xlings-res` is at its project
  cap, `tools/mirror_orgs.py`); the same bytes, each with its `.sha256`. Being GPL, the release holds
  upstream's source archive too, `qemu-esp_develop_<v>_<date>-src.tar.xz`
- Checksums: the release's asset digests; linux x86_64, linux aarch64 and windows were downloaded
  and hashed, and agreed
- Auto-update: no (the version key is derived from the tag and its date)

## Linking

Linux: dynamic glibc. DT_NEEDED: pixman, libgcrypt, libz, SDL2, libslirp and glibc's libraries;
`xim:glibc`, `xim:pixman`, `xim:libgcrypt`, `xim:zlib`, `xim:sdl2`, `xim:libslirp`.
Windows: the executable imports Windows' own DLLs only.

## What the hooks do

- install: moves the archive's `qemu/` tree into place and rewrites the prefix in libfdt's
  pkg-config file, which named upstream's build machine
- config: registers `qemu-system-xtensa`
- uninstall: removes it
- System impact: none

## Verification

linux x86_64, isolated home: `-machine help` lists the machines, and the chip's ROM runs from
`share/qemu`. With `-nic user,model=open_eth` the ESP32 machine started.
On `-M esp32s3`, a flash image from `espflash save-image --chip esp32s3 --merge` boots through
ESP-IDF's bootloader when the program has an application descriptor in flash-mapped memory;
`-kernel <elf>` enters the program in the reset state, with no stack and register windows off.
With the mirror set to CN (xlings 2027.1.1.2) it installed from GitCode, and the loader took
every library, pixman to glibc, from the xlings home.
linux aarch64 and windows: hashes and imports only; not run.

## Revision log

- 2027-01-02 — added at 9.2.2-2026.11.09.
