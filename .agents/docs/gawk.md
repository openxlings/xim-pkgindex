# gawk

GNU Awk — the pattern scanning and processing language, the awk of every autotools build. Status: `stable`.

- Upstream: https://www.gnu.org/software/gawk/ (`GPL-3.0-or-later`)
- Namespace: `xim`
- Platforms: `linux` (`x86_64`, `aarch64`)

## Source

- Tier: a resource built here (`xlings-res`), by the factory, from upstream's own release tarball: the first tier of the graphics stack (`tools/res/graphics/tiers.sh` TH), built with `tools/res/build.sh gawk 5.4.2` (`.github/workflows/res-build.yml`) in a container pinned by digest.
- Input: `gawk-5.4.2.tar.xz`, sha256 `b95e4909533b5f988c6b5e5539b3b3ddf76e7d7df02ca2e5b5b7d6f62db78e6a` in `tools/res/inputs.txt`.
- GLOBAL: `https://github.com/xlings-res/gawk/releases/download/5.4.2/gawk-5.4.2-linux-<arch>.tar.gz`
- CN: `https://gitcode.com/xlings-res-1/gawk/releases/download/5.4.2/gawk-5.4.2-linux-<arch>.tar.gz` (a GitCode shard org: `xlings-res` is at its project cap, `tools/mirror_orgs.py`, pinned in `.github/mirror-orgs.json`)
- Checksums: the sha256 of each archive is the one of the build that was published; a second build in a fresh container gave the same bytes on both architectures (`--twice`, `rebuild.json`).
- Auto-update: `extensions.autoupdate` follows the `xlings-res` releases.

## Linking

- `libc.so.6`, `libm.so.6` (`readelf -d`), on both architectures.
- No RPATH/RUNPATH naming a build path, no DWARF, and no build-machine path in any file (`check_payload`, `scrub-builder-paths.py`, `check_factory_paths`).

## What the hooks do

- install: unpacks the archive (`strip = 1`) and stamps the payload's dependency closure with `selfcontain.seal`.
- config: registers `gawk` with xvm.
- uninstall: removes the xvm registration. System impact: none; everything is under the install directory and the declared sysroot assets.

## Verification

- `pytest tests/g/test_gawk.py -m "static or isolation"` locally; the lifecycle and verify levels (install, the program through its shim, uninstall) run in CI.
- Both architectures built natively in the resource factory (`ubuntu-24.04`, `ubuntu-24.04-arm`).

## Revision log

- 2026-12-09 — added at `5.4.2` (a build helper of the graphics stack, built in the factory from then on: design `.agents/docs/2026-12-09-graphics-gtk4-stack-closure-design.md`, 1.4).
