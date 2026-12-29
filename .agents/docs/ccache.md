# ccache

Fast C/C++ compiler cache; provides `ccache`, `status = "stable"`.

- Upstream: https://github.com/ccache/ccache (GPL-3.0-or-later)
- Namespace: `ccache` (the upstream's owner, who produced the binaries). The package id is `ccache:ccache`.
- Platforms: `linux` (`x86_64`, `aarch64`), `macosx` (`x86_64`, `aarch64`), `windows` (`x86_64`, `aarch64`). Upstream also publishes `glibc`, `riscv64`, `s390x`, and `.tar.xz` variants, which are outside xlings' `archs` matrix.

## Source

- Tier: upstream release (`https://github.com/ccache/ccache/releases`)
- GLOBAL:
  - Linux: `ccache-${version}-linux-${arch}-musl-static.tar.gz`
  - macOS: `ccache-${version}-darwin.tar.gz` (universal Mach-O binary containing both `x86_64` and `arm64`)
  - Windows: `ccache-${version}-windows-${arch}.zip`
- CN: none (no verified CN mirror; clients fall back to `GLOBAL`).
- Checksums: computed locally via `sha256sum` across all five downloaded official release archives.
- Auto-update: yes (`extensions.autoupdate` using `${tag}` and `${version}` across all six platform/arch targets).

## Linking

- Linux (`x86_64`): static-pie linked musl ELF executable (`readelf -d`: no `DT_NEEDED`/`RPATH`/`RUNPATH`; `readelf -l`: no `PT_INTERP`). Zero `runtime` dependencies declared.
- macOS: `ccache-4.14.4-darwin/ccache` verified via `file` as a universal Mach-O binary (`x86_64` + `arm64`).
- Linux (`aarch64`), macOS (`x86_64`, `aarch64`), Windows (`x86_64`, `aarch64`): official release archives; not executed locally on this host.

## What the hooks do

- install: every upstream archive wraps its files in `ccache-<version>-<platform>/`. Extracts via `tar -xzf --strip-components=1` + `chmod +x` on POSIX (with pre-extracted directory fallback), or `libs/payload.lua` `payload.unpack{ extracted = { stem }, strip = 1 }` on Windows, and asserts `ccache`/`ccache.exe` plus `LICENSE.md` via `payload.require`.
- config: registers `ccache` via `xvm.add("ccache", { bindir = pkginfo.install_dir() })`.
- uninstall: removes `ccache` via `xvm.remove("ccache")`.
- System impact: none outside `$XLINGS_HOME`.

## Verification

- Verified locally (Linux `x86_64`):
  - All five `v4.14.4` release archives downloaded and SHA-256 recorded via `sha256sum`.
  - Linux `x86_64` binary confirmed `static-pie linked`, `NO_DYNAMIC_NEEDED`, `STATIC_NO_INTERP`.
  - `darwin` binary confirmed universal Mach-O (`x86_64` + `arm64`).
  - `ccache --version` outputs `ccache version 4.14.4` and confirms `GPL-3.0-or-later`.
  - `CCACHE_DIR=<tmp> ccache --show-stats` exits cleanly and prints `Cache size`.
  - `pytest tests/c/test_ccache.py -m "static or isolation" -v` passed (15 passed).
  - `python3 tools/xpkg_ci.py inspect --only ccache` passed.
- Not run locally: isolated `xlings install` lifecycle (`TestIndex`/`TestLifecycle`/`TestVerify`), and live installs on `linux/aarch64`, `macosx` (`x86_64`, `aarch64`), and `windows` (`x86_64`, `aarch64`).

## Revision log

- 2026-12-26 — added at `4.14.4`: initial `spec = "2"` recipe covering Linux (`x86_64`, `aarch64` musl-static), macOS (universal `x86_64` + `arm64`), and Windows (`x86_64`, `aarch64`). `namespace = "ccache"` (distribution policy X1; upstream owner `ccache/ccache`).
