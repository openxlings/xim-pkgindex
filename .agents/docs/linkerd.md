# linkerd

Linkerd service-mesh CLI, providing `linkerd`. This recipe follows the official
**edge development channel**, not a vendor's stable distribution (`status = "dev"`).
The upstream project no longer publishes stable artifacts; see https://linkerd.io/releases/.

- Upstream: https://github.com/linkerd/linkerd2 (Apache-2.0)
- Namespace: `xim`; official binaries, not rebuilt or repackaged
- Release: `edge-26.11.3`, published 2026-11-27
- Platforms: Linux and macOS x86_64/aarch64; Windows x86_64
- Windows aarch64 is absent from this upstream release and is not claimed.

## Source

- Tier 1: official repository release https://github.com/linkerd/linkerd2/releases/tag/edge-26.11.3
- GLOBAL: `https://github.com/linkerd/linkerd2/releases/download/edge-26.11.3/linkerd2-cli-edge-26.11.3-<suffix>`
- CN: none verified; `ci = { mirror = true }` opts into post-merge mirroring.
- No checksum sidecars are published for this release. Authoritative SHA256s are
  the GitHub release API asset `digest` fields; compare each complete download.
- Auto-update: manual. Channel-qualified edge tags and the complete five-asset
  matrix require explicit release review; no unverified updater policy is enabled.
- Local verification transport: bounded official CDN byte ranges, with
  `gh-proxy.org` used only to transport remaining ranges after CDN timeouts.
  Final complete-file hashes must match the independent official API digests;
  that proxy is not a recipe resource, CN mirror, or install-time dependency.

| Suffix | Architecture | SHA256 |
|---|---|---|
| linux-amd64 | Linux x86_64 | `474466af61cb16b1d411032e75fe758055c8f31354bbd54be658ea8ff9055cb0` |
| linux-arm64 | Linux aarch64 | `8ba38645ea8958fb763e7b040f8dc9c0074ed4eff61b1fc0cc2022c5452c7b3e` |
| darwin | macOS x86_64 | `a4aaf9fc2cfb00bee2a10686fe811466c7ca432ea8ede35aef7283ba3d0e7ff0` |
| darwin-arm64 | macOS aarch64 | `56ea9d82e9ad543b741bd0f0ce83eec2b8e1ddbb61b16895c0b053011f454889` |
| windows.exe | Windows x86_64 | `8656075726b883f06a52a970132269d4620f1c60c9d6bec63fa77a41db38bf45` |

## Linking

Both Linux payloads are standalone Go ELF executables. Check complete-file
`readelf -d` output for their empty dynamic sections and absence of `DT_NEEDED`;
no external Linux runtime dependency is declared. macOS uses its OS libraries;
Windows is a native PE executable. There is no archive extraction or compilation.

## What the hooks do

- install: assert the download exists, move it to `linkerd` (`linkerd.exe` on
  Windows), set executable permission on POSIX, assert the installed payload.
- installed: check the actual platform-specific executable using `payload.present`.
- config: verify the payload and register only `linkerd` with xvm.
- uninstall: remove the `linkerd` registration; xlings removes its payload.
- System impact: none outside the managed payload and xvm registration. No PATH,
  shell profile, kubeconfig, Kubernetes cluster, service, or system configuration changes.

## Verification

- xlings 2026.11.23.1 resolves the exact upstream version `edge-26.11.3`, including
  its `latest` alias. No SemVer renaming or stable-channel substitution is needed.
- Mirrored pytest covers metadata, the five-resource matrix, edge status,
  isolation, index registration, install, client version, and xvm registration.
- Functional smoke renders real CRD manifests through the installed shim with
  `linkerd install --crds --ignore-cluster`, asserting the ServiceProfile CRD and
  group/kind. It uses temporary HOME/XDG paths and a nonexistent kubeconfig.
- Direct acceptance uses an isolated XLINGS_HOME, a copied native client, shared
  index libraries, verified upstream assets via `config --add-archives`, then
  install/run/reinstall/remove/remove and checks payload, registration, and shim.
- Fresh-home shim activation encountered the shared client issue
  https://github.com/openxlings/xlings/issues/748. Native `xlings use linkerd
  local:edge-26.11.3` repairs bootstrap; clean removal precedes ordinary reinstall
  acceptance. The recipe and tests do not synthesize shims or hide missing routes.
- Local execution host: Linux x86_64. Other binaries receive byte/hash/header and
  cross-host resolver checks, not runtime claims. No live-cluster testing.

## Revision log

- 2026-11-30 — added `edge-26.11.3`, preserving upstream's edge-qualified version.
