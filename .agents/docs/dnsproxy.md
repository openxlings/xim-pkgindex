# dnsproxy

`dnsproxy` is AdGuardTeam's standalone DNS proxy for plain DNS and encrypted DNS protocols (DoH, DoT, DoQ, and DNSCrypt). This package is stable and provides the `dnsproxy` command without installing a system service or changing host DNS configuration.

- Upstream: https://github.com/AdguardTeam/dnsproxy (Apache-2.0)
- Namespace: `xim`
- Platforms: Linux x86_64/aarch64, macOS x86_64/aarch64, Windows x86_64/aarch64. The recipe follows every supported desktop asset published in v0.86.0; other upstream GOOS/GOARCH assets are not claimed.

## Source

- Tier: official repository release
- GLOBAL: `https://github.com/AdguardTeam/dnsproxy/releases/download/v${version}/dnsproxy-${os}-${arch_alias}-v${version}.${ext}` is represented as explicit per-platform/per-architecture URLs because archive suffixes and platform names differ.
- CN: none yet (a maintainer will add it); `ci = { mirror = true }` opts into post-merge mirroring.
- Checksums: SHA256 values are from the v0.86.0 GitHub release asset digest listing. All six archives were downloaded, hashed locally, and matched the authoritative release digests; archive layouts were inspected for each platform and architecture.
- Auto-update: no. Upstream archive names/layouts differ by platform and each update needs manual release-matrix and payload verification.

## Linking

The Linux x86_64 and aarch64 binaries are statically linked Go ELFs. `readelf -d` reports no dynamic section, so no runtime library dependencies are declared.

## What the hooks do

- install: moves the extracted official platform directory into the versioned payload, then asserts `dnsproxy`, `LICENSE`, `config.dist.yaml`, and `README.md` are present.
- config: registers only `dnsproxy` through xvm with the package directory as its bindir.
- uninstall: removes the xvm registration.
- System impact: none outside the xlings package/subos directories; no service, resolver, shell profile, or host PATH changes.

## Verification

Static and isolation tests cover the complete six-asset release matrix, official hashes, hook API use, and isolation policies. Linux lifecycle verification installs the package and runs `dnsproxy --version`, `dnsproxy --help`, and a local UDP DNS query through the proxy to a loopback-only stub upstream; no external DNS service or privileged port is used. Direct macOS, Windows, and aarch64 runtime installs were not run locally; their official asset layouts, release digests, and Linux static linkage were inspected where applicable, and CI covers platform installation.

## Revision log

- 2026-11-30 — added v0.86.0 from the official release assets.
