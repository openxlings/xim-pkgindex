# beszel

Stable, self-contained Beszel monitoring **hub**, providing `beszel`. The agent is
not included; connecting agents and operating a persistent server are user tasks.

- Upstream: https://github.com/henrygd/beszel (MIT)
- Namespace: `xim` (unmodified official binaries)
- Platforms: Linux and macOS x86_64/aarch64; Windows x86_64.
  Upstream v0.21.2 has no Windows aarch64 hub (its ARM64 agent is different).

## Source

- Tier: 1, official repository release v0.21.2.
- GLOBAL: `https://github.com/henrygd/beszel/releases/download/v0.21.2/beszel_{linux,darwin}_{amd64,arm64}.tar.gz`
  and `beszel_windows_amd64.zip` under the same release.
- CN: none yet; `ci = { mirror = true }` opts into maintainer publishing after merge.
- Checksums: upstream `beszel_0.21.2_checksums.txt`, cross-checked against downloaded
  bytes for all five supported assets and GitHub's release-asset SHA256 digests.
- Auto-update: no. Manual bumps inspect the flat payload layout and embedded hub UI,
  and remeasure the Linux runtime closure before advancing `latest`.

## Linking

Both Linux architectures are static Go ELF binaries; `readelf -d` reports no
dynamic section, hence no DT_NEEDED or runtime package dependencies. The official
GoReleaser configuration sets `CGO_ENABLED=0`. The hub includes its web UI.

## What the hooks do

- install: extracts the flat official archive into the package's own directory;
  POSIX extraction avoids moving shared runtime contents, and Windows ZIP handling
  uses the existing payload helper. Asserts the actual hub executable.
- installed: checks the same executable used by installation's closing assertion.
- config: registers only `beszel` with xvm, pointing at the package root.
- uninstall: removes that registration; xlings owns package-directory removal.
- System impact: none. No services, firewall rules, profiles, PATH edits, host
  packages or application database are created by the hooks. Users choose when
  and where to run `beszel serve`; the upstream CLI also has its own update command,
  which is not invoked by the recipe or tests.

## Verification

Linux x86_64 with xlings 2026.11.23.1, a throwaway `XLINGS_HOME` and temporary
application HOME/XDG directories:

- `pytest tests/b/test_beszel.py -m "static or isolation or index" -v`.
- Local-overlay registration (including shared `libs`), search, pinned install,
  payload inspection, second install, removal, second removal and overlay removal.
- `pytest tests/b/test_beszel.py -m "lifecycle or verify" -v`: actual xvm shim,
  version, loopback-only ephemeral hub using a temporary database, health API,
  upstream health CLI, and embedded HTML UI response.
- Removal inspection covers both the xvm workspace and shim.

Linux aarch64 and macOS/Windows were not executable on the available Linux x86_64
host: their downloaded archives/layouts/hashes were inspected, and both Linux ELF
architectures were inspected. No agent connectivity, long-running monitoring,
OAuth, alerts, email delivery, browser interaction or public-network serving was tested.

## Revision log

- 2026-11-30 — added official hub 0.21.2; deliberately excludes agent/service setup.
