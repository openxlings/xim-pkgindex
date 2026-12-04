# nnn

nnn is a terminal file manager and disk-usage analyzer; this recipe provides its offline directory browser as the `nnn` command.

- Upstream: https://github.com/jarun/nnn (BSD-2-Clause)
- Namespace: `xim`
- Platforms: Linux x86_64 only. The v5.3 release publishes no Linux aarch64, macOS, or Windows binary; the source archive is not treated as a prebuilt.

## Source

- Tier: upstream GitHub release
- GLOBAL: `https://github.com/jarun/nnn/releases/download/v${version}/nnn-musl-static-${version}.x86_64.tar.gz`
- CN: none yet; `ci.mirror` opts the GLOBAL asset into index mirroring.
- Checksums: v5.3's GitHub release asset digest is SHA-256 `ba36a4013f6bea3150e27c6ecfd550ce77abb6c90d6aa376466ec60d17ac3345`; the downloaded 209,447-byte archive matched. The gzip archive contains one executable, `nnn-musl-static`.
- Auto-update: not enabled; the pinned updater's check was blocked by GitHub API rate limiting, so future tags and their asset digests require manual verification.

## Linking

The selected upstream musl-static ELF is x86-64 and has no dynamic section (`readelf -d`); no runtime dependencies are needed.

## What the hooks do

- install: extract the official flat tarball into the package's own directory, rename `nnn-musl-static` to `nnn`, and assert the executable is present.
- config: register `nnn` through xvm from the package directory.
- uninstall: remove the `nnn` xvm registration.
- System impact: no host configuration, shell profile, system path, or service changes. nnn runs interactively in the caller's terminal; no plugins are installed or configured.

## Verification

- Downloaded the v5.3 Linux asset, checked its SHA-256, archive member, executable permissions and x86-64 ELF metadata. `readelf -d` reported no dynamic section.
- Automated verification is performed in an isolated `XLINGS_HOME`; the functional test opens a temporary directory through the installed xvm shim in a PTY with isolated HOME/XDG paths and checks its offline file listing.
- Not covered: install/runtime on Linux aarch64, macOS, or Windows because upstream does not publish those binaries.

## Revision log

- 2026-11-30 — added v5.3 official static Linux x86_64 release.
