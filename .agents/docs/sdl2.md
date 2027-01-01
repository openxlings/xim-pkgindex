# sdl2

SDL 2, `libSDL2-2.0.so.0`; no command. A dependency of `qemu-riscv-esp` and `qemu-xtensa-esp`.
Status: stable.

- Upstream: https://github.com/libsdl-org/SDL (Zlib)
- Namespace: `xim`
- Platforms: linux x86_64/aarch64. Nothing in the index needs it elsewhere.

## Source

- Tier: well-known third-party release (conda-forge), as published
- GLOBAL: `https://conda.anaconda.org/conda-forge/<subdir>/sdl2-2.30.10-<build>.conda`
- CN: `https://gitcode.com/xlings-res-2/sdl2/releases/download/<version>/sdl2-<version>-<build>.conda` (a GitCode shard org: `xlings-res` is at its project cap, `tools/mirror_orgs.py`); the same bytes
- Checksums: computed from the downloaded bytes
- Auto-update: no (conda-forge's later `sdl2` packages are sdl2-compat over SDL 3)

## Linking

dynamic glibc; DT_NEEDED names glibc's libraries alone. `xim:libX11`, `xim:libXext` and
`xim:libXfixes` are declared for what SDL opens with `dlopen()` to show a window on X11. OpenGL,
Vulkan, ALSA and PulseAudio are not declared.

## What the hooks do

- install: unpacks the `.conda`, keeps the library and its licence, writes the run path
- config: declares the library to the SubOS
- uninstall: removes it
- System impact: none

## Verification

linux x86_64: installed in an isolated home; under `qemu-system-riscv32 -display sdl` the loader
took libSDL2, libX11 and libXext from the home. No window was opened. aarch64: the build's
DT_NEEDED was read; not installed.

## Revision log

- 2027-01-02 — added at 2.30.10.
- 2027-01-02 — CN added on GitCode, each file with its `.sha256`; `ci.mirror` removed;
  `revision` 1, `floor` 0.
