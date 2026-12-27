# oxipng

Multithreaded lossless PNG optimizer written in Rust; provides `oxipng`, `status = "stable"`.

- Upstream: https://github.com/shssoichiro/oxipng (MIT)
- Namespace: `shssoichiro` (the upstream's owner, who produced the binaries)
- Platforms: `linux` (`x86_64`, `aarch64`), `macosx` (`x86_64`, `aarch64`), `windows` (`x86_64`). Upstream also publishes `i686-pc-windows-msvc` and `.deb` packages, which are outside xlings' `archs` matrix, and publishes no Windows ARM64 archive.

## Source

- Tier: upstream release (`https://github.com/shssoichiro/oxipng/releases`)
- GLOBAL: `https://github.com/shssoichiro/oxipng/releases/download/v${version}/oxipng-${version}-${arch}-<triple>.<ext>` (`linux` musl `.tar.gz`, `apple-darwin` `.tar.gz`, `pc-windows-msvc` `.zip`)
- CN: none (no verified CN mirror; clients fall back to `GLOBAL`).
- Checksums: computed locally via `sha256sum` across all five downloaded official release archives.
- Auto-update: yes (`extensions.autoupdate` using `${tag}` and `${version}` across all five platform/arch targets).

## Linking

- Linux (`x86_64`): static-pie linked musl ELF executable (`readelf -d`: no `DT_NEEDED`/`RPATH`/`RUNPATH`; `readelf -l`: no `PT_INTERP`). Zero `runtime` dependencies declared.
- Linux (`aarch64`), macOS (`x86_64`, `aarch64`), Windows (`x86_64`): official release archives; not executed locally on this host.

## What the hooks do

- install: every upstream archive wraps its files in `oxipng-<version>-<triple>/`. POSIX extracts with `tar -xzf --strip-components=1` (or moves that directory if the archive was already extracted) and `chmod +x`. Windows uses `payload.unpack{ extracted = { stem }, strip = 1 }`. Both paths then `payload.require` `oxipng`/`LICENSE` or `oxipng.exe`/`LICENSE.txt`.
- config: registers `oxipng` via `xvm.add("oxipng", { bindir = pkginfo.install_dir() })`.
- uninstall: removes `oxipng` via `xvm.remove("oxipng")`.
- System impact: none outside `$XLINGS_HOME`.

## Verification

- Verified locally (Linux `x86_64`), isolated `XLINGS_HOME`:
  - Five `v10.2.1` official archives hashed with `sha256sum`. The Linux `x86_64` digest was also accepted by `xlings install`.
  - Installed `oxipng` is static-pie (`readelf -d`: no `DT_NEEDED`/`RPATH`/`RUNPATH`; `readelf -l`: no `PT_INTERP`). Payload also contains `LICENSE`, `README.md`, `CHANGELOG.md`, `MANUAL.txt`.
  - `oxipng --version` outputs `oxipng 10.2.1`.
  - `oxipng -o 4` on a synthetic 16x16 uncompressed RGB PNG writes a smaller file with a valid PNG header.
  - `pytest tests/o/test_oxipng.py -v`: 20 passed (static, isolation, index, install, version, PNG optimize, xvm).
  - Reinstall of the same version is a no-op. `xlings remove` drops the shim; a second remove warns and does not fail.
  - `python3 tools/xpkg_ci.py inspect --only oxipng` passed (`mirror: false`).
- Not run locally: `linux/aarch64`, `macosx` (`x86_64`, `aarch64`), `windows` (`x86_64`).

## Revision log

- 2026-12-26 — added at `10.2.1`: initial `spec = "2"` recipe covering Linux (`x86_64`, `aarch64` musl), macOS (`x86_64`, `aarch64`), and Windows (`x86_64`).
