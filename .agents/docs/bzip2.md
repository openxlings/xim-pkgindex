# bzip2

bzip2 — the block-sorting compressor, its command-line tools and libbz2. Status: `stable`.

- Upstream: https://sourceware.org/bzip2/ (`BSD-4-Clause`)
- Namespace: `xim`
- Platforms: `linux` (`x86_64`, `aarch64`)

## Source

- Tier: a resource built here (`xlings-res`), by the factory, from upstream's own release tarball: the first tier of the graphics stack (`tools/res/graphics/tiers.sh` TH), built with `tools/res/build.sh bzip2 1.0.8` (`.github/workflows/res-build.yml`) in a container pinned by digest.
- Input: `bzip2-1.0.8.tar.gz`, sha256 `ab5a03176ee106d3f0fa90e381da478ddae405918153cca248e682cd0c4a2269` in `tools/res/inputs.txt`.
- GLOBAL: `https://github.com/xlings-res/bzip2/releases/download/1.0.8/bzip2-1.0.8-linux-<arch>.tar.gz`
- CN: `https://gitcode.com/xlings-res-1/bzip2/releases/download/1.0.8/bzip2-1.0.8-linux-<arch>.tar.gz` (a GitCode shard org: `xlings-res` is at its project cap, `tools/mirror_orgs.py`, pinned in `.github/mirror-orgs.json`)
- Checksums: the sha256 of each archive is the one of the build that was published; a second build in a fresh container gave the same bytes on both architectures (`--twice`, `rebuild.json`).
- Auto-update: `extensions.autoupdate` follows the `xlings-res` releases.

## Linking

- `libc.so.6` (`readelf -d`), on both architectures. Declares `libbz2.so.1.0`.
- No RPATH/RUNPATH naming a build path, no DWARF, and no build-machine path in any file (`check_payload`, `scrub-builder-paths.py`, `check_factory_paths`).

## What the hooks do

- install: unpacks the archive (`strip = 1`) and stamps the payload's dependency closure with `selfcontain.seal`.
- config: registers `bzip2`, `bzip2recover`, `bunzip2`, `bzcat` with xvm; declares its libraries into the subos sysroot.
- uninstall: removes the xvm registration. System impact: none; everything is under the install directory and the declared sysroot assets.

## Verification

- `pytest tests/b/test_bzip2.py -m "static or isolation"` locally; the lifecycle and verify levels (install, the program through its shim, uninstall) run in CI.
- Both architectures built natively in the resource factory (`ubuntu-24.04`, `ubuntu-24.04-arm`).

## Revision log

- 2026-12-09 — added at `1.0.8` (a build helper of the graphics stack, built in the factory from then on: design `.agents/docs/2026-12-09-graphics-gtk4-stack-closure-design.md`, 1.4).
