# libcurl

`libcurl.so.4` (shared, OpenSSL and zlib), its headers and `libcurl.pc`. `xim:curl` stays the static CLI. Status: `stable`.

- Upstream: https://curl.se (`curl`)
- Namespace: `xim`
- Platforms: `linux` (`x86_64`, `aarch64`)

## Source

- Tier: a resource built here (`xlings-res`), by the factory, from upstream's own source: `tools/res/build.sh libcurl 8.23.0` (`.github/workflows/res-build.yml`), in a container pinned by digest.
- Input: `curl-8.23.0.tar.xz`, upstream's release asset, sha256 `8dadd7d2536a314f982ad05a651b713f426bf7d02cc2c76cffb9796f2218e6c5` in `tools/res/inputs.txt`.
- GLOBAL: `https://github.com/xlings-res/libcurl/releases/download/8.23.0/libcurl-8.23.0-linux-<arch>.tar.gz`
- CN: `https://gitcode.com/xlings-res-1/libcurl/releases/download/8.23.0/libcurl-8.23.0-linux-<arch>.tar.gz` (a GitCode shard org, `tools/mirror_orgs.py`)
- Checksums: the sha256 of each archive is the one of the build that was published; a second independent build of the same inputs gave the same bytes on both architectures.
- Auto-update: `extensions.autoupdate` follows the `xlings-res` releases.

## Linking

- `libcurl.so.4.8.0` needs `libssl.so.3`, `libcrypto.so.3`, `libz.so.1` and `libc.so.6`; the first three come from `xim:openssl@3.1.5` and `xim:zlib@1.3.1`, declared with `xim:glibc`. No nghttp2, brotli, zstd, libidn2, libpsl or ssh.
- `libcurl.pc` resolves from the subos alone (`pkg-config --cflags --libs libcurl`).
- No RPATH/RUNPATH, no DWARF, and no build-machine path in any file (`check_elf_hygiene --strict-tmp`, `tools/res/build.sh`).

## What the hooks do

- install: unpacks the archive (`strip = 1`) and stamps the payload's dependency closure with `selfcontain.seal`.
- config: registers the package, declares its libraries, headers, and pkg-config files into the subos sysroot.
- uninstall: removes the xvm registration. System impact: none; everything is under the install directory and the declared sysroot assets.

## Verification

- `pytest tests/l/test_libcurl.py -m "static or isolation"` locally; the lifecycle and verify levels (install, header and soname in the subos, pkg-config, uninstall) run in CI.
- Both architectures built natively in the resource factory (`ubuntu-24.04`, `ubuntu-24.04-arm`).

## Revision log

- 2026-12-09 — added at `8.23.0` (the shared libraries `mysql` needs: issues #1265, #1266, #1267).
