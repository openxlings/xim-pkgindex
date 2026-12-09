# flex

flex — the fast lexical analyser generator: it turns a regular-expression description into a C scanner. Status: `stable`.

- Upstream: https://github.com/westes/flex (`BSD-2-Clause`)
- Namespace: `xim`
- Platforms: `linux` (`x86_64`, `aarch64`)

## Source

- Tier: a resource built here (`xlings-res`), by the factory, from upstream's own release tarball: the first tier of the graphics stack (`tools/res/graphics/tiers.sh` TH), built with `tools/res/build.sh flex 2.7.18` (`.github/workflows/res-build.yml`) in a container pinned by digest.
- Input: `flex-2.7.18.tar.gz`, sha256 `c4c3c44ba8b8688b5004224a4667ba86a5a896b513ed67559bc63f474e58f261` in `tools/res/inputs.txt`.
- GLOBAL: `https://github.com/xlings-res/flex/releases/download/2.7.18/flex-2.7.18-linux-<arch>.tar.gz`
- CN: `https://gitcode.com/xlings-res-1/flex/releases/download/2.7.18/flex-2.7.18-linux-<arch>.tar.gz` (a GitCode shard org: `xlings-res` is at its project cap, `tools/mirror_orgs.py`, pinned in `.github/mirror-orgs.json`)
- Checksums: the sha256 of each archive is the one of the build that was published; a second build in a fresh container gave the same bytes on both architectures (`--twice`, `rebuild.json`).
- Auto-update: `extensions.autoupdate` follows the `xlings-res` releases.

## Linking

- `libc.so.6`, `libm.so.6` (`readelf -d`), on both architectures.
- No RPATH/RUNPATH naming a build path, no DWARF, and no build-machine path in any file (`check_payload`, `scrub-builder-paths.py`, `check_factory_paths`).

## What the hooks do

- install: unpacks the archive (`strip = 1`) and stamps the payload's dependency closure with `selfcontain.seal`.
- config: registers `flex` with xvm.
- uninstall: removes the xvm registration. System impact: none; everything is under the install directory and the declared sysroot assets.

## Verification

- `pytest tests/f/test_flex.py -m "static or isolation"` locally; the lifecycle and verify levels (install, the program through its shim, uninstall) run in CI.
- Both architectures built natively in the resource factory (`ubuntu-24.04`, `ubuntu-24.04-arm`).

## Revision log

- 2026-12-09 — added at `2.7.18` (a build helper of the graphics stack, built in the factory from then on: design `.agents/docs/2026-12-09-graphics-gtk4-stack-closure-design.md`, 1.4).
