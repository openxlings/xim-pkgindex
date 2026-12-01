# istioctl

Stable Istio CLI for configuration analysis and mesh diagnostics. Provides only
`istioctl`, not an Istio server, mesh deployment, Kubernetes cluster or kubectl.

- Upstream: https://github.com/istio/istio (Apache-2.0)
- Namespace: `xim`
- Release: `1.32.0`
- Popularity: 38,544 GitHub stars observed through the repository API on 2026-11-30.
- Platforms: Linux and macOS x86_64/aarch64; Windows x86_64. Upstream has no
  dedicated Windows aarch64 asset. Linux armv7 is outside this index's desktop matrix.

## Source

- Tier: 1, the upstream project's official GitHub release.
- GLOBAL: `https://github.com/istio/istio/releases/download/1.32.0/istioctl-1.32.0-<platform>-<arch>.<ext>`.
  Platform spellings are `linux`, `osx`, `win`; architectures `amd64`, `arm64`.
- Dedicated CLI archives avoid downloading/installing the full Istio distribution.
- CN: none yet; `ci = { mirror = true }` opts into maintainer-managed mirroring.
- Checksums: upstream's corresponding `.sha256` sidecars and GitHub release-asset
  SHA256 digests, compared with SHA256 computed from all five downloaded archives.
- Auto-update: manual for now. Pinned updater inspect succeeded, but check first
  hit an unauthenticated API rate limit and the authenticated attempt timed out.
  Do not enable automated release advancement before verifying its full check.

## Linking and layout

All five dedicated archives are flat and contain the single `istioctl` executable
(`istioctl.exe` on Windows). Both Linux architectures are static Go ELF binaries:
`readelf -d` reports no dynamic section, so no runtime library dependency is declared.
macOS and Windows execution must be verified by their CI runners.

## Hooks

- install: extract the flat archive directly into the package's own directory;
  use the shared payload helper for Windows ZIP extraction. If the client has
  removed the archive, move only its named executable, never the shared runtimedir.
  Assert the executable exists and ensure the POSIX execute bit.
- installed: check the executable rather than a directory or metadata marker.
- config/uninstall: add/remove the unique `istioctl` xvm program registration.
- System impact: none; no profile, PATH, services, cluster or application config changes.
  Kubernetes credentials are needed only for commands users explicitly run against a cluster.

## Verification

Linux x86_64 acceptance uses xlings 2026.11.23.1 (the CI pin), a throwaway
`XLINGS_HOME`, and an isolated application HOME/XDG/KUBECONFIG:

- `pytest tests/i/test_istioctl.py -m "static or isolation" -v`
- `pytest tests/i/test_istioctl.py -m index -v`
- Bootstrap a copy of the real xlings client inside the temporary home's `bin/`;
  unset inherited `XLINGS_BIN`/`XLINGS_SUBOS_LIB`. Register the local recipe with
  shared `libs/` beside both indexes. Warm only its download cache with independently
  SHA256-verified upstream bytes; normal GitHub CDN downloads stalled locally.
  Install `local:istioctl@1.32.0`, inspect the executable and run the actual xvm shim.
- `pytest tests/i/test_istioctl.py -m "lifecycle or verify" -v` checks client-only
  version and offline analysis: a valid Namespace succeeds, then a VirtualService
  referencing a missing gateway reports error diagnostic `IST0101`. Upstream JSON
  mode intentionally returns zero even for error diagnostics; tests inspect severity.
- Install again, remove twice, and verify the shim and xvm registration are gone.

Linux aarch64, macOS and Windows payloads are downloaded/hashed/inspected but not
executed locally; no live-cluster operation or mesh installation is tested.

## Revision log

- 2026-11-30 — added 1.32.0 using only the dedicated official CLI assets.
