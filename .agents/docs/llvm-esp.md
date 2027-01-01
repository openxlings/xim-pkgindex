# llvm-esp

Espressif's clang, lld and binary tools for its Xtensa and RISC-V chips, with their bare-metal C and
C++ libraries. Commands `clang`, `clang++`, `lld`, `ld.lld`, `llvm-*`, each with the flavor `esp`.
Also an mcpp toolchain, `xim:llvm-esp@<version>`. Status: stable.

- Upstream: https://github.com/espressif/llvm-project (Apache-2.0 with LLVM exception); the
  libraries' licences are under `third-party-licenses/` in the archive
- Namespace: `xim`
- Platforms: linux x86_64/aarch64, macosx x86_64/aarch64, windows x86_64. Upstream also publishes
  linux armhf, which the index does not serve.
- Version: `22.1.4-2026.08.25` for the release `esp-22.1.4_20260825`.

## Source

- Tier: upstream release, as published
- GLOBAL: `https://github.com/espressif/llvm-project/releases/download/esp-<v>_<date>/clang-esp-<v>_<date>-<target>.tar.xz`
- CN: `https://gitcode.com/xlings-res-2/llvm-esp/releases/download/<version>/clang-esp-<v>_<date>-<target>.tar.xz` (a GitCode shard org: `xlings-res` is at its project cap, `tools/mirror_orgs.py`); the same bytes
- Checksums: the release's asset digests; all five archives were downloaded or streamed and hashed,
  and agreed
- Auto-update: no (the version key is derived from the tag and its date)

## Size

About 430 MB packed and 2.7 GB unpacked (linux x86_64). `lib/clang-runtimes` is 2.0 GB of it: 12
RISC-V and 8 Xtensa library sets. The archive is installed whole. What a build of firmware does not
use, if the index ever repacks it: `clang-tidy`, `clangd`, `llc`, `dsymutil`, `libLTO`,
`clang-format` (about 400 MB on linux x86_64).

## Linking

Linux: dynamic glibc. DT_NEEDED: `libstdc++.so.6`, `libgcc_s.so.1`, on x86_64 `libz.so.1`, and
glibc's libraries; `xim:glibc`, `xim:gcc-runtime`, `xim:zlib`. macOS links libSystem and libc++.
Windows ships its own `libc++.dll` and imports otherwise Windows' DLLs.

## What the hooks do

- install: moves the archive's `esp-clang/` tree into place and writes `.mcpp-toolchain.json`
  (schema 2, family llvm), which the archive has none of
- config: registers the commands with the flavor `esp`, bound to no release, so that it does not
  take the names from `xim:llvm`
- uninstall: removes them
- System impact: none

## Verification

linux x86_64, isolated home: `clang --print-targets` lists xtensa and riscv32; a freestanding C++
file compiles and links for `--target=xtensa-esp-elf -mcpu=esp32`, `-mcpu=esp32s3` and
`--target=riscv32-esp-elf -march=rv32imc -mabi=ilp32`. The default target is
`riscv32-esp-unknown-elf`. The libraries of the Xtensa chips are built for register windows:
code compiled for call0 (`-Xclang -target-feature -Xclang -windowed`; there is no `-mabi` for this
target) links with them without a message and fails at the first call into them. Other hosts: hashes and the dependencies of clang and lld only; not run.

## Revision log

- 2027-01-02 — added at 22.1.4-2026.08.25.
- 2027-01-02 — CN added on GitCode, each archive with its `.sha256`; `revision` 1, `floor` 0.
