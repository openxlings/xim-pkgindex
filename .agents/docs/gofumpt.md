# gofumpt

A stricter, gofmt-compatible Go source formatter; provides the stable `gofumpt` CLI.

- Upstream: https://github.com/mvdan/gofumpt (BSD-3-Clause)
- Namespace: `xim`; official upstream executables, not rebuilt or repacked.
- Release: v0.12.0; 4,113 upstream GitHub stars observed on 2026-11-30.
- Platforms: Linux and macOS x86_64/aarch64; Windows x86_64.
  Upstream publishes no Windows ARM64 executable in this release. Upstream's
  32-bit Linux/Windows binaries are outside this desktop x86_64/aarch64 matrix.

## Source

- Tier: 1, upstream's official GitHub release.
- GLOBAL: `https://github.com/mvdan/gofumpt/releases/download/v${version}/gofumpt_v${version}_${os}_${arch_alias}`;
  upstream OS names are `linux`/`darwin`/`windows`, architectures `amd64`/`arm64`,
  and Windows alone appends `.exe`.
- CN: none yet; `ci = { mirror = true }` opts into maintainer publication after merge.
- Checksums: upstream publishes no checksum sidecar. All five SHA256 values match
  authoritative GitHub release asset `digest` fields and the complete downloaded bytes.
  Download verification used the official GitHub CDN, not a third-party mirror.
- Auto-update: GLOBAL-only `extensions.autoupdate` with all five resources required.
  Pinned updater c60835a1f00f902dd02f85739d5be9680cd52754 `inspect` accepts the matrix;
  authenticated `check --package xim:gofumpt` reports v0.12.0 up-to-date.

## Linking

`file` identifies both Linux payloads as statically linked Go ELF executables;
`readelf -d` reports no dynamic section for both x86_64 and aarch64. No runtime
packages or Go toolchain are required. macOS/Windows use the upstream binaries
and native OS facilities; no separately packaged runtime is declared.

## What the hooks do

- install: copy the raw download to `gofumpt` or `gofumpt.exe`, chmod on POSIX,
  and assert the executable exists using the shared `payload` helper.
- installed: check the actual executable, not merely its directory.
- config: register only `gofumpt` with xvm, pointing to the package root.
- uninstall: remove that registration; xlings removes the isolated payload.
- System impact: none outside the package/SubOS; no profiles, PATH, services,
  host package manager or user Go configuration are modified.

## Verification

- All five asset downloads match official SHA256 digests; both Linux ELF
  architectures have no `DT_NEEDED` dependencies.
- Raw Linux x86_64 v0.12.0 formats Go source from stdin offline; the observed
  output preserves `Sum` semantics, normalizes spacing and removes an extra blank line.
- Mirrored tests cover metadata/isolation/index registration, actual payload and
  shim presence, idempotent install/remove, registry cleanup, offline stdin
  formatting, formatting idempotence and rejection of malformed Go input.
- Scoped checks: `pytest tests/g/test_gofumpt.py -m 'static or isolation' -v`,
  `-m index -v`, and `-m 'lifecycle or verify' -v` with isolated `XLINGS_HOME`.
- Only Linux x86_64 is locally runnable; Linux aarch64, both macOS variants and
  Windows x86_64 have resource/hash verification only, not native execution.

## Revision log

- 2026-11-30 — added v0.12.0 from upstream raw executables; no build/extraction step.
