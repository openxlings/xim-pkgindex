# libaio

`libaio.so.1` and `libaio.h`: the Linux kernel asynchronous I/O library that database runtimes (mysql) load. Status: `stable`.

- Upstream: https://pagure.io/libaio (`LGPL-2.1`)
- Namespace: `xim`
- Platforms: `linux` (`x86_64`, `aarch64`)

## Source

- Tier: a resource built here (`xlings-res`), by the factory, from upstream's own source: `tools/res/build.sh libaio 0.3.113` (`.github/workflows/res-build.yml`), in a container pinned by digest.
- Input: `libaio_0.3.113.orig.tar.gz` from the Debian archive snapshot (upstream's own tarball), sha256 `2c44d1c5fd0d43752287c9ae1eb9c023f04ef848ea8d4aafa46e9aedb678200b` in `tools/res/inputs.txt`.
- GLOBAL: `https://github.com/xlings-res/libaio/releases/download/0.3.113/libaio-0.3.113-linux-<arch>.tar.gz`
- CN: `https://gitcode.com/xlings-res-2/libaio/releases/download/0.3.113/libaio-0.3.113-linux-<arch>.tar.gz` (a GitCode shard org, `tools/mirror_orgs.py`)
- Checksums: the sha256 of each archive is the one of the build that was published; a second independent build of the same inputs gave the same bytes on both architectures.
- Auto-update: `extensions.autoupdate` follows the `xlings-res` releases.

## Linking

- `libaio.so.1.0.2` needs `libc.so.6` only (`readelf -d`), on both architectures. Declares `xim:glibc`.
- No `.pc` (upstream ships none).
- No RPATH/RUNPATH, no DWARF, and no build-machine path in any file (`check_elf_hygiene --strict-tmp`, `tools/res/build.sh`).

## What the hooks do

- install: unpacks the archive (`strip = 1`) and stamps the payload's dependency closure with `selfcontain.seal`.
- config: registers the package, declares its libraries, headers, and pkg-config files into the subos sysroot.
- uninstall: removes the xvm registration. System impact: none; everything is under the install directory and the declared sysroot assets.

## Verification

- `pytest tests/l/test_libaio.py -m "static or isolation"` locally; the lifecycle and verify levels (install, header and soname in the subos, uninstall) run in CI.
- Both architectures built natively in the resource factory (`ubuntu-24.04`, `ubuntu-24.04-arm`).

## Revision log

- 2026-12-09 — added at `0.3.113` (the shared libraries `mysql` needs: issues #1265, #1266, #1267).
