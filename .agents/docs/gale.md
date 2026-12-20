# gale

Local multi-protocol AI gateway (OpenAI, Claude, Gemini, and OpenAI Responses) with stream-safe failover. Exposes `gale` (CLI) and `gale-desktop` (native desktop window & tray). Status: `dev` (pre-1.0).

- Upstream: https://github.com/gale-labs/gale (Apache-2.0)
- Namespace: `xim`
- Platforms: Linux `x86_64`, macOS `aarch64` (`arm64`), Windows `x86_64`. Upstream does not publish Linux `aarch64`, macOS `x86_64`, or Windows `aarch64` binaries.

## Source

- Tier: official repository release (`https://github.com/gale-labs/gale/releases/tag/v0.9.1`)
- GLOBAL:
  - Linux `x86_64`: `gale-v${version}-linux-x86_64.tar.gz`
  - macOS `aarch64`: `gale-v${version}-macos-arm64.tar.gz`
  - Windows `x86_64`: `gale-v${version}-windows-x86_64.zip`
- CN: none yet (no verified CN mirror; `GLOBAL` only)
- Checksums: taken from the release's `SHA256SUMS` and verified against downloaded bytes on all three archives:
  - `0.9.1`:
    - Linux `x86_64`: `54746291d0619a8eb339c1cc66a83aa380d7a68e4be7cf926e5bc1a36b2b0f90`
    - macOS `aarch64`: `0653100108d3784a6d30255f97448d345b8e5d72c41c683dfe312f5d38364b23`
    - Windows `x86_64`: `6be4992bf439e6356f5514478597ca2aa04666630adedd8c1e39125589c118a2`
  - `0.9.0`:
    - Linux `x86_64`: `8db1befaaddc1f78e074535a18df701e29d9c233c38f1fef9924d7d437911f08`
    - macOS `aarch64`: `b017f55f174e64ac71d59bb1af377f74fe53705117b0eb2fa42ee4d09178b323`
    - Windows `x86_64`: `4557e64cf6810d2df03882b3d8acf63f5a8c018aa5c254a35de47604568d6d2f`
- Auto-update: yes (`extensions.autoupdate`, `GLOBAL` only)

## Linking

On Linux `x86_64`, the root `gale` CLI is a dynamically linked glibc ELF (`RUNPATH=$ORIGIN`, `DT_NEEDED`: `libm.so.6`, `libc.so.6`, `ld-linux-x86-64.so.2`, max symbol version `GLIBC_2.38`), so `xpm.linux.deps.runtime` declares `xim:glibc@>=2.39`. The sibling `gale-desktop` app is a shell launcher invoking its own bundled `lib/desktop/ld-linux-x86-64.so.2` and private library closure (`57` shared libraries + `gale-desktop.resources/`).

## What the hooks do

- install: relies on `spec = "3"` with `strip = 1` and verifies both `gale` (`gale.exe`) and `gale-desktop` (`gale-desktop.exe`) exist in `pkginfo.install_dir()`.
- config: registers `gale` via `xvm.add("gale", { bindir = pkginfo.install_dir() })` and `gale-desktop` bound to `gale@<version>` via `xvm.add("gale-desktop", { bindir = ..., binding = "gale@" .. pkginfo.version() })`, plus a Windows Start Menu shortcut (`Gale` via `xim.pkgindex.shortcut`) when `gale-desktop.exe` is present. `gale-desktop` is intentionally omitted from `programs` because it is a GUI executable without a `--version` flag (it accepts `--help` / `--serve`).
- uninstall: removes the Windows Start Menu shortcut (`shortcut.remove{ name = "Gale" }`) and removes both `gale-desktop` and `gale` for the installed version key (including `namespace:` qualification when installed from a secondary index).
- System impact: none outside the package install directory, xvm shim registration, and the Windows Start Menu entry on Windows.

## Verification

- Verified on Linux `x86_64` in an isolated `XLINGS_HOME` with `xlings 2026.12.20.1`: add-xpkg, search, install, `gale --version` (`0.9.1`), `gale-desktop --help`, repeat install, remove, repeat remove, and `--remove-xpkg` (verifying both `gale` and `gale-desktop` shims/workspace entries are cleanly removed).
- macOS `aarch64` and Windows `x86_64` archives were downloaded and checksum-verified against `SHA256SUMS` (archive layouts checked with `tar -tzf` / `zipfile`), not executed locally; left to CI.

## Revision log

- 2026-12-20 — added at `0.9.0`.
- 2026-12-20 — bumped to `0.9.1`, registered `gale-desktop` via xvm binding, and added Windows Start Menu shortcut (`xim.pkgindex.shortcut`).
