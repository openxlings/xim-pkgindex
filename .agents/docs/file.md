# file

file — it tells a file's type from its contents, and libmagic, the database engine it runs on. Status: `stable`.

- Upstream: https://www.darwinsys.com/file/ (`BSD-2-Clause`)
- Namespace: `xim`
- Platforms: `linux` (`x86_64`, `aarch64`)

## Source

- Tier: a resource built here (`xlings-res`), by the factory, from upstream's own release tarball: the first tier of the graphics stack (`tools/res/graphics/tiers.sh` TH), built with `tools/res/build.sh file 5.47` (`.github/workflows/res-build.yml`) in a container pinned by digest.
- Input: `file-5.47.tar.gz`, sha256 `45672fec165cb4cc1358a2d76b5d57d22876dcb97ab169427ac385cbe1d5597a` in `tools/res/inputs.txt`.
- GLOBAL: `https://github.com/xlings-res/file/releases/download/5.47/file-5.47-linux-<arch>.tar.gz`
- CN: `https://gitcode.com/xlings-res-1/file/releases/download/5.47/file-5.47-linux-<arch>.tar.gz` (a GitCode shard org: `xlings-res` is at its project cap, `tools/mirror_orgs.py`, pinned in `.github/mirror-orgs.json`)
- Checksums: the sha256 of each archive is the one of the build that was published; a second build in a fresh container gave the same bytes on both architectures (`--twice`, `rebuild.json`).
- Auto-update: `extensions.autoupdate` follows the `xlings-res` releases.

## Linking

- `libc.so.6`, `libm.so.6`, `libz.so.1` (`readelf -d`), on both architectures. Declares `libmagic.so.1` and `lib/pkgconfig/libmagic.pc`.
- No RPATH/RUNPATH naming a build path, no DWARF, and no build-machine path in any file (`check_payload`, `scrub-builder-paths.py`, `check_factory_paths`).

## What the hooks do

- install: unpacks the archive (`strip = 1`) and stamps the payload's dependency closure with `selfcontain.seal`. relocates the pkg-config prefix.
- config: registers `file` with xvm; sets `MAGIC` to the payload's `share/misc/magic`; declares its libraries, its pkg-config file into the subos sysroot; projects the magic database into the subos and sets `MAGIC` to it.
- uninstall: removes the xvm registration. System impact: none; everything is under the install directory and the declared sysroot assets.

## Verification

- `pytest tests/f/test_file.py -m "static or isolation"` locally; the lifecycle and verify levels (install, the program through its shim, uninstall) run in CI.
- Both architectures built natively in the resource factory (`ubuntu-24.04`, `ubuntu-24.04-arm`).

## Revision log

- 2026-12-09 — added at `5.47` (a build helper of the graphics stack, built in the factory from then on: design `.agents/docs/2026-12-09-graphics-gtk4-stack-closure-design.md`, 1.4).
