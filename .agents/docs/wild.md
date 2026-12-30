# wild

A very fast linker for Linux and WebAssembly. Provides `wild` (stable).

- Upstream: https://github.com/wild-linker/wild (Apache-2.0 OR MIT)
- Namespace: `wild-linker` (the upstream's owner, who produced the binaries)
- Platforms: `linux` (`x86_64`, `aarch64`). Upstream publishes Linux binaries only (no macOS/Windows). `riscv64gc` is omitted because it was not tested on this runner.

## Source

- Tier: upstream release (`wild-linker/wild` GitHub Releases; note release tags have no `v` prefix)
- GLOBAL: `https://github.com/wild-linker/wild/releases/download/${version}/wild-linker-${version}-${arch_alias}.tar.gz`
- CN: none yet (`ci = { mirror = true }` marks it eligible for a maintainer's `xlings-res` copy)
- Checksums: GitHub Release API digests for `0.11.0`, verified by downloading both tarballs and running `sha256sum` locally (exact match).
- Auto-update: yes (`extensions.autoupdate`, GLOBAL only)

## Linking

- Both `x86_64-unknown-linux-musl` and `aarch64-unknown-linux-musl` are **true static-pie musl ELFs** (`readelf -d` / `readelf -l`: no `PT_INTERP`, no `DT_NEEDED`).
- Declares no runtime dependencies (`deps` omitted).

## What the hooks do

- `install`: moves the unpacked tarball directory into `pkginfo.install_dir()` and checks `wild`.
- `config`: registers `wild` via `xvm.add("wild", { bindir = pkginfo.install_dir() })`.
- `uninstall`: removes `wild` via `xvm.remove("wild")`.
- System impact: none outside the package install directory and xvm shim.

## Verification

- Downloaded `wild-linker-0.11.0-x86_64-unknown-linux-musl.tar.gz` and `wild-linker-0.11.0-aarch64-unknown-linux-musl.tar.gz`; verified SHA-256 checksums, archive layout, and static-pie ELF status.
- On `linux/x86_64`, ran `wild --version` (`Wild 0.11.0 non-git-build (compatible with GNU linkers)`) and linked/ran a C program via `gcc -B<ldwrap>`.
- Ran full 10-step isolated `XLINGS_HOME` lifecycle with `xlings 2026.12.20.2`.
- Ran `pytest tests/w/test_wild.py -m "static or isolation" -v` and repo check scripts.
- Not run: `linux/aarch64` runtime execution.

## Revision log

- 2026-12-26 — added at `0.11.0`: true static-pie musl builds on Linux (`x86_64`, `aarch64`), zero runtime deps.
