# nali

Stable offline IP-geolocation and CDN annotation CLI; provides `nali`.

- Upstream: https://github.com/zu1k/nali (MIT; 4,105 GitHub stars observed 2026-11-30).
- Namespace: `xim` (unmodified official binaries).
- Platforms: Linux and macOS x86_64/aarch64; Windows x86_64.
- Windows aarch64 is absent upstream. Upstream's Linux `armv8` is GOARCH=arm64;
  `armv5`, `armv6`, and `armv7` are 32-bit ARM and are not substituted.

## Source

- Tier 1: upstream's official GitHub release `v0.8.1`.
- GLOBAL: `https://github.com/zu1k/nali/releases/download/v0.8.1/nali-<target>-v0.8.1.<ext>`.
- Targets: `linux-amd64`, `linux-armv8`, `darwin-amd64`, `darwin-arm64`
  (single-executable `.gz`); `windows-amd64` (`.zip`).
- CN: none verified; `ci = { mirror = true }` opts into maintainer mirroring.
- Integrity: every resource has an official adjacent `.sha256` sidecar; compare
  it to the downloaded archive's SHA256 before admitting a version.
- Auto-update: manual. Each release needs checksum-sidecar, single-gzip layout,
  and `armv8` architecture verification across the complete five-target matrix.

## Linking

Upstream builds with `CGO_ENABLED=0`. Both Linux executables have no dynamic
section (`readelf -d`), so neither has `DT_NEEDED` or runtime dependencies.
Both Mach-O targets load only macOS system libraries/frameworks (libSystem,
libresolv, CoreFoundation, Security); Windows imports only `kernel32.dll`.

## What the hooks do

- install: put only the executable in the package root. POSIX inputs are gzip
  streams, not tar archives; use the framework's extracted executable when
  present, otherwise decompress with the base system's `gzip`. For the flat
  Windows zip, use `payload.unpack` and rename `nali-windows-amd64.exe`.
- Both `installed()` and `install()` assert that the actual executable exists.
- config: register only `nali` with xvm; uninstall: remove that registration.
- System impact: no shell/profile/PATH changes, service management, elevated
  access, or application execution during install/config/uninstall.

## Runtime data

The upstream CLI initializes its config/data directory even for help/version.
Set `NALI_HOME` to isolate both. Real IP queries require an initial geolocation
database; missing databases can trigger upstream downloads. No databases are
bundled, downloaded, or configured by the package hooks. Users are responsible
for database sources and their licenses.

The functional test supplies a tiny local `cdn.yml`, annotates
`edge.example.test` through the actual shim, and checks structured JSON. It also
checks Bash completion generation. Both use temporary `NALI_HOME` and blocked
HTTP(S) proxies; neither needs live geodata or the user's configuration.

## Verification

Resource verification covers all five official archives and their sidecars.
Native lifecycle/functional verification is limited to Linux x86_64 with xlings
2026.11.23.1. macOS, Windows, and Linux aarch64 execution require CI or native
machines; byte/layout inspection does not count as native runtime validation.
Scoped checks are `pytest tests/n/test_nali.py -m 'static or isolation or index'`
and `pytest tests/n/test_nali.py -m 'lifecycle or verify'`, using an isolated
`XLINGS_HOME` and a local overlay containing the shared `libs/` modules.

## Revision log

- 2026-11-30 — added 0.8.1 with five official desktop resources and offline tests.
