# tombi

TOML formatter, linter, and language server CLI written in Rust. Provides the `tombi` command (`status = "stable"`).

- Upstream: https://github.com/tombi-toml/tombi (MIT)
- Namespace: `xim`
- Platforms: `linux` (`x86_64`, `aarch64`), `macosx` (`x86_64`, `aarch64`), `windows` (`x86_64`, `aarch64`). `arm-unknown-linux-gnueabihf` and `x86_64-unknown-illumos` are omitted because they are outside the index's standard platform/architecture matrix.

## Source

- Tier: official repository release (`tombi-toml/tombi`)
- GLOBAL: `https://github.com/tombi-toml/tombi/releases/download/v${version}/tombi-cli-${version}-${arch}-<triple>.{tar.gz,zip}`
- CN: none yet (`ci = { mirror = true }` marks eligibility for a maintainer's `xlings-res` copy)
- Checksums: GitHub release asset `digest` fields for `v1.12.7`, verified against local `sha256sum` of all 6 downloaded assets.
- Auto-update: yes (`extensions.autoupdate`, upstream has 1,271 stars)

## Linking

No runtime dependencies declared on any platform:

- `linux/x86_64`: static-PIE musl ELF (`DYN`, no `PT_INTERP`, zero `DT_NEEDED`).
- `linux/aarch64`: static musl ELF (`EXEC`, no dynamic section, no `PT_INTERP`).
- `windows/x86_64` and `windows/aarch64`: PE imports contain only Windows OS DLLs (`kernel32.dll`, `advapi32.dll`, `bcryptprimitives.dll`, `api-ms-win-core-synch-l1-2-0.dll`, `ws2_32.dll`, `ntdll.dll`, `crypt32.dll`, `bcrypt.dll`, `shell32.dll`, `combase.dll`, `userenv.dll`); no `VCRUNTIME140.dll`.
- `macosx/x86_64` and `macosx/aarch64`: official Apple Darwin binaries (not run locally).

## What the hooks do

- install: uses `xim.pkgindex.payload.unpack` (POSIX `.tar.gz` moves wrapper directory `tombi-cli-${version}-${triple}` into `pkginfo.install_dir()`; Windows flat `.zip` extracts `tombi.exe` and `tombi.pdb` directly via `System32\tar.exe`), then asserts `tombi` / `tombi.exe` with `payload.require`.
- config: registers `tombi` via `xvm.add("tombi", { bindir = pkginfo.install_dir() })`.
- uninstall: removes `tombi` via `xvm.remove("tombi")`.
- System impact: none.

## Verification

- Local Linux `x86_64` isolated `XLINGS_HOME`: add, search, install, `tombi --version`, `tombi format --check`, `tombi lint`, reinstall no-op, remove, repeat remove, `--remove-xpkg`.
- All 6 release asset SHA-256 digests downloaded and verified locally against GitHub release digests.
- Not run locally: `linux/aarch64`, `macosx/x86_64`, `macosx/aarch64`, `windows/x86_64`, `windows/aarch64` (covered by archive layout/hash/linkage inspection and PR CI where hosted runners exist).

## Revision log

- 2026-12-26 — added at 1.12.7: initial spec-2 recipe covering all 6 standard platform/arch assets.
