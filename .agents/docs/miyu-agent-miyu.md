# miyu-agent:miyu

Miyu terminal edition (`miyu` core + `miyu-tui` + bundled `resources/`), stable. Provides the `miyu` command.

- Upstream: https://github.com/miyu-agent/miyu (`AGPL-3.0-or-later`)
- Namespace: `miyu-agent` (upstream owner, not in `.github/official-owners.txt`)
- Platforms: linux (`x86_64`, `aarch64`), macosx (`aarch64`), windows (`x86_64`). `macos x86_64` and `windows aarch64` are not published by upstream.

## Source

- Tier: official repository release (`github.com/miyu-agent/miyu/releases`)
- GLOBAL:
  - linux: `https://github.com/miyu-agent/miyu/releases/download/v${version}/miyu-${version}-linux-${arch}.tar.gz`
  - macosx: `https://github.com/miyu-agent/miyu/releases/download/v2026.12.10/miyu-2026.12.10-macos-aarch64.tar.gz`
  - windows: `https://github.com/miyu-agent/miyu/releases/download/v2026.12.10/miyu-2026.12.10-windows-x86_64.zip`
- CN: none yet
- Checksums: taken from upstream `SHA256SUMS` at `v2026.12.10` and verified against downloaded bytes.
- Auto-update: yes (`extensions.autoupdate`, upstream has > 50 stars)

## Linking

- Linux (`x86_64` measured on `v2026.12.10`): dynamic glibc.
  - `miyu`, `miyu-tui`: `NEEDED` `libgcc_s.so.1`, `libm.so.6`, `libc.so.6`; max symbol versions `GLIBC_2.39`, `GCC_4.2.0`.
  - `miyu-extract`, `miyu-sandbox`, `miyu-watchdog`: `NEEDED` `libgcc_s.so.1`, `libc.so.6`; max symbol versions `GLIBC_2.34`, `GCC_4.2.0`.
  - Declared `deps.runtime = { "xim:glibc@>=2.39", "xim:gcc-runtime@>=15.1.0" }`.
- macOS (`aarch64`): system frameworks/libSystem only.
- Windows (`x86_64`): upstream builds MSVC with `-C target-feature=+crt-static` (checked by `xtask/src/dist/check/crt.rs`); no `xim:vcruntime` needed.

## What the hooks do

- install: unpacks the single top-level directory `miyu-<version>-<os>-<arch>/` into `pkginfo.install_dir()` (`fs.extract(..., { strip = 1 })` on Unix; `payload.unpack` on Windows), sets `+x` on Unix executables via `fs.chmod`, asserts all executables, `LICENSE`, and `resources/` are present.
- config: registers `miyu` with `xvm.add("miyu", { bindir = pkginfo.install_dir() })`. Helper binaries (`miyu-extract`, `miyu-sandbox`, `miyu-watchdog`, `miyu-tui`) stay beside `miyu` in the install directory.
- uninstall: `xvm.remove("miyu")`.
- System impact: none. Deliberately omits upstream `install.sh`'s `sudo`/host package manager installation, `~/.local/bin` symlink, `~/.local/share/mime/packages/miyu.xml`, and `install.toml` (so `miyu upgrade` does not treat the xlings store as a `script` install).

## Verification

- Verified locally in an isolated `XLINGS_HOME` on Linux `x86_64` (see PR description).
- Not run locally: Linux `aarch64`, macOS `aarch64`, Windows `x86_64` (verified by CI).

## Revision log

- 2026-12-31 — added at `2026.12.10`: initial spec-2 recipe for `miyu-agent:miyu` (terminal edition).
