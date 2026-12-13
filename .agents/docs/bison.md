# bison

GNU Bison — the parser generator that turns an LALR(1) grammar into a C parser (the GNU yacc). Status: `stable`.

- Upstream: https://www.gnu.org/software/bison/ (`GPL-3.0-or-later`)
- Namespace: `xim`
- Platforms: `linux` (`x86_64`, `aarch64`)

## Source

- Tier: a resource built here (`xlings-res`), by the factory, from upstream's own release tarball: the first tier of the graphics stack (`tools/res/graphics/tiers.sh` TH), built with `tools/res/build.sh bison 3.8.2` (`.github/workflows/res-build.yml`) in a container pinned by digest.
- Input: `bison-3.8.2.tar.xz`, sha256 `9bba0214ccf7f1079c5d59210045227bcf619519840ebfa80cd3849cff5a5bf2` in `tools/res/inputs.txt`.
- GLOBAL: `https://github.com/xlings-res/bison/releases/download/3.8.2/bison-3.8.2-linux-<arch>.tar.gz`
- CN: `https://gitcode.com/xlings-res-1/bison/releases/download/3.8.2/bison-3.8.2-linux-<arch>.tar.gz` (a GitCode shard org: `xlings-res` is at its project cap, `tools/mirror_orgs.py`, pinned in `.github/mirror-orgs.json`)
- Checksums: the sha256 of each archive is the one of the build that was published; a second build in a fresh container gave the same bytes on both architectures (`--twice`, `rebuild.json`).
- Auto-update: `extensions.autoupdate` follows the `xlings-res` releases.

## Linking

- `libc.so.6` (`readelf -d`), on both architectures.
- No RPATH/RUNPATH naming a build path, no DWARF, and no build-machine path in any file (`check_payload`, `scrub-builder-paths.py`, `check_factory_paths`).

## What the hooks do

- install: unpacks the archive (`strip = 1`) and stamps the payload's dependency closure with `selfcontain.seal`.
- config: registers `bison`, `yacc` with xvm; sets `BISON_PKGDATADIR` to the payload's `share/bison`.
- uninstall: removes the xvm registration. System impact: none; everything is under the install directory and the declared sysroot assets.

## Verification

- `pytest tests/b/test_bison.py -m "static or isolation"` locally; the lifecycle and verify levels (install, the program through its shim, uninstall) run in CI.
- Both architectures built natively in the resource factory (`ubuntu-24.04`, `ubuntu-24.04-arm`).

## Revision log

- 2026-12-09 — added at `3.8.2` (a build helper of the graphics stack, built in the factory from then on: design `.agents/docs/2026-12-09-graphics-gtk4-stack-closure-design.md`, 1.4).
