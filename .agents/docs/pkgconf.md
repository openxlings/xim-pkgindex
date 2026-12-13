# pkgconf

pkgconf — the compiler configuration tool every build system asks for as `pkg-config`, with libpkgconf. Status: `stable`.

- Upstream: http://pkgconf.org/ (`ISC`)
- Namespace: `xim`
- Platforms: `linux` (`x86_64`, `aarch64`)

## Source

- Tier: a resource built here (`xlings-res`), by the factory, from upstream's own release tarball: the first tier of the graphics stack (`tools/res/graphics/tiers.sh` TH), built with `tools/res/build.sh pkgconf 3.0.11` (`.github/workflows/res-build.yml`) in a container pinned by digest.
- Input: `pkgconf-3.0.11.tar.xz`, sha256 `d0cd841bc8e55b9da888106c00dc256d05b7d1d8e5a46f4be4eb4c5125bd2dc4` in `tools/res/inputs.txt`.
- GLOBAL: `https://github.com/xlings-res/pkgconf/releases/download/3.0.11/pkgconf-3.0.11-linux-<arch>.tar.gz`
- CN: `https://gitcode.com/xlings-res-1/pkgconf/releases/download/3.0.11/pkgconf-3.0.11-linux-<arch>.tar.gz` (a GitCode shard org: `xlings-res` is at its project cap, `tools/mirror_orgs.py`, pinned in `.github/mirror-orgs.json`)
- Checksums: the sha256 of each archive is the one of the build that was published; a second build in a fresh container gave the same bytes on both architectures (`--twice`, `rebuild.json`).
- Auto-update: `extensions.autoupdate` follows the `xlings-res` releases.

## Linking

- `libc.so.6` (`readelf -d`), on both architectures. Declares `libpkgconf.so.8` and `lib/pkgconfig/libpkgconf.pc`.
- No RPATH/RUNPATH naming a build path, no DWARF, and no build-machine path in any file (`check_payload`, `scrub-builder-paths.py`, `check_factory_paths`).

## What the hooks do

- install: unpacks the archive (`strip = 1`) and stamps the payload's dependency closure with `selfcontain.seal`. relocates the pkg-config prefix.
- config: registers `pkgconf`, `pkg-config` with xvm; declares its libraries, its pkg-config file into the subos sysroot.
- uninstall: removes the xvm registration. System impact: none; everything is under the install directory and the declared sysroot assets.

## Verification

- `pytest tests/p/test_pkgconf.py -m "static or isolation"` locally; the lifecycle and verify levels (install, the program through its shim, uninstall) run in CI.
- Both architectures built natively in the resource factory (`ubuntu-24.04`, `ubuntu-24.04-arm`).

## Revision log

- 2026-12-09 — added at `3.0.11` (a build helper of the graphics stack, built in the factory from then on: design `.agents/docs/2026-12-09-graphics-gtk4-stack-closure-design.md`, 1.4).
