# libslirp

User-mode TCP/IP networking library, `libslirp.so.0`; no command. A dependency of
`qemu-riscv-esp` and `qemu-xtensa-esp`. Status: stable.

- Upstream: https://gitlab.freedesktop.org/slirp/libslirp (BSD-3-Clause)
- Namespace: `xim`
- Platforms: linux x86_64/aarch64. Nothing in the index needs it elsewhere.

## Source

- Tier: well-known third-party release (conda-forge), as published
- GLOBAL: `https://conda.anaconda.org/conda-forge/<subdir>/libslirp-4.9.4-<build>.conda`
- CN: `https://gitcode.com/xlings-res-3/libslirp/releases/download/<version>/libslirp-<version>-<build>.conda` (a GitCode shard org: `xlings-res` is at its project cap, `tools/mirror_orgs.py`); the same bytes
- Checksums: computed from the downloaded bytes
- Auto-update: no (conda-forge names a build, not only a version)

## Linking

dynamic glibc. DT_NEEDED: `libglib-2.0.so.0`, `libc.so.6`. Declared `xim:glibc` and
`xim:glib@>=2.88.3`, the version the build asks for.

## What the hooks do

- install: unpacks the `.conda` (zip, then zstd tar), keeps the library and its licence, writes the
  run path (`selfcontain.seal`)
- config: declares the library to the SubOS
- uninstall: removes it
- System impact: none

## Verification

linux x86_64: installed in an isolated home; the loader resolves its whole closure inside the home.
aarch64: the build's DT_NEEDED was read; not installed.

## Revision log

- 2027-01-02 — added at 4.9.4.
- 2027-01-02 — CN added on GitCode, each file with its `.sha256`; `ci.mirror` removed;
  `revision` 1, `floor` 0.
