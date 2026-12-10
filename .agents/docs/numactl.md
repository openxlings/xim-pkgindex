# numactl

`libnuma.so.1`, its headers and `numa.pc`: the NUMA policy library database runtimes (mysql) load. The numactl programs are not part of the payload. Status: `stable`.

- Upstream: https://github.com/numactl/numactl (`LGPL-2.1`, `GPL-2.0`)
- Namespace: `xim`
- Platforms: `linux` (`x86_64`, `aarch64`)

## Source

- Tier: a resource built here (`xlings-res`), by the factory, from upstream's own source: `tools/res/build.sh numactl 2.0.19` (`.github/workflows/res-build.yml`), in a container pinned by digest.
- Input: `numactl-2.0.19.tar.gz`, upstream's release asset, sha256 `f2672a0381cb59196e9c246bf8bcc43d5568bc457700a697f1a1df762b9af884` in `tools/res/inputs.txt`.
- GLOBAL: `https://github.com/xlings-res/numactl/releases/download/2.0.19/numactl-2.0.19-linux-<arch>.tar.gz`
- CN: `https://gitcode.com/xlings-res-4/numactl/releases/download/2.0.19/numactl-2.0.19-linux-<arch>.tar.gz` (a GitCode shard org, `tools/mirror_orgs.py`)
- Checksums: the sha256 of each archive is the one of the build that was published; a second independent build of the same inputs gave the same bytes on both architectures.
- Auto-update: `extensions.autoupdate` follows the `xlings-res` releases.

## Linking

- `libnuma.so.1.0.0` needs `libc.so.6` (and, on x86_64, the loader's soname) only (`readelf -d`). Declares `xim:glibc`.
- `numa.pc` resolves from the subos alone (`pkg-config --cflags --libs numa`).
- No RPATH/RUNPATH, no DWARF, and no build-machine path in any file (`check_elf_hygiene --strict-tmp`, `tools/res/build.sh`).

## What the hooks do

- install: unpacks the archive (`strip = 1`) and stamps the payload's dependency closure with `selfcontain.seal`.
- config: registers the package, declares its libraries, headers, and pkg-config files into the subos sysroot.
- uninstall: removes the xvm registration. System impact: none; everything is under the install directory and the declared sysroot assets.

## Verification

- `pytest tests/n/test_numactl.py -m "static or isolation"` locally; the lifecycle and verify levels (install, header and soname in the subos, pkg-config, uninstall) run in CI.
- Both architectures built natively in the resource factory (`ubuntu-24.04`, `ubuntu-24.04-arm`).

## Revision log

- 2026-12-09 — added at `2.0.19` (the shared libraries `mysql` needs: issues #1265, #1266, #1267).
