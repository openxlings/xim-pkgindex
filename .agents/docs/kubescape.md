# kubescape

Kubescape scans Kubernetes clusters and local manifests for security posture issues. The package supplies the `kubescape` CLI; cluster scans and security checks requiring downloaded frameworks are intentionally not run as offline smoke tests.

- Upstream: https://github.com/kubescape/kubescape (Apache-2.0; 12,008 GitHub stars observed 2026-11-30)
- Namespace: `xim`
- Platforms: Linux, macOS, and Windows on x86_64 and aarch64, matching v4.0.21 upstream release archives.

## Source

- Tier: official upstream GitHub release
- GLOBAL: `https://github.com/kubescape/kubescape/releases/download/v${version}/kubescape_${version}_{linux,darwin,windows}_${arch_alias}.tar.gz`
- CN: none yet; `ci.mirror = true` opts into index mirroring.
- Checksums: all six complete archives matched the official `checksums.sha256` from release v4.0.21 and the independently fetched GitHub release-asset digests. Interrupted local transfers were recovered with byte ranges; the final Windows ARM64 archive SHA256 is `66caacd9eec9039f442f1004a10b63d6280c90ea8d30e111ef13e566700b9476`.
- Auto-update: not enabled; this contribution pins the verified 4.0.21 resource matrix. Future releases require manual resource and lifecycle verification.

## Linking

Both Linux Go binaries have no dynamic section (`readelf -d`), and `ldd` on x86_64 reports it is not a dynamic executable. The macOS archives contain Mach-O x86_64 and arm64 executables; the Windows archives contain PE32+ x86-64 and Aarch64 executables. Windows x86_64 imports only `kernel32.dll`. No runtime dependencies are declared.

## What the hooks do

- install: extracts the platform-specific tar.gz into the package's own install directory; Windows uses `%SystemRoot%\\System32\\tar.exe` (bsdtar), then asserts the expected executable exists.
- config: registers `kubescape` with xvm.
- uninstall: removes the xvm registration.
- System impact: no shell/profile, PATH, cluster, host configuration, service, or credential changes.

## Verification

- All six complete official archives matched both upstream checksum sources. Each tar.gz contains `LICENSE`, `README.md`, and `kubescape` or `kubescape.exe`; both Linux payloads are static Go binaries.
- Local transport: original GitHub URLs with alternate official CDN routes, plus a public `gh-proxy.org` transport for interrupted byte ranges. Every reconstructed archive was checked against independent official SHA256 values; no proxy URL is declared in the recipe, its hooks, or the mirror configuration.
- Scoped validation entry points: `pytest tests/k/test_kubescape.py -v --tb=short`, and an isolated install, actual shim execution, repeated install/remove, and registration cleanup. The throwaway home uses a copied native xlings 2026.11.23.1 client, local helper libraries, and a verified official archive cache; no real user configuration is used.
- A new-home workspace/shim bootstrap issue is tracked at [xlings#748](https://github.com/openxlings/xlings/issues/748); no workaround is embedded in the package or tests.
- Offline functional smoke is `kubescape completion bash`, which generates shell completion without accessing cluster credentials or downloading frameworks.
- Cluster and manifest scanning was not run: a trustworthy security assertion needs an explicit local fixture/framework set and would otherwise trigger external framework retrieval or cluster discovery.
- Linux aarch64 and macOS/Windows payload execution were not run locally.

## Revision log

- 2026-11-30 — added at 4.0.21 with official six-architecture release resources.
