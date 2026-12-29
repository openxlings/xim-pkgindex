# noema

Noema is a lightweight multi-Agent <-> multi-IM channel bridge managed with `xlings subos`, distributed as a dual-arch openkal `.okb` bundle with prebuilt web assets. Provides the `noema` command (`status = "dev"`).

- Upstream: https://github.com/ACG-j/noema (MIT)
- Namespace: `acg-j` (the upstream's owner, who produced the binaries). The package id is `acg-j:noema`.
- Platforms: `linux` (`x86_64`, `aarch64`), `macosx` (`x86_64`, `aarch64`), `windows` (`x86_64`, `aarch64`) — single universal `.okb` archive

## Source

- Tier: upstream release
- GLOBAL: `https://github.com/ACG-j/noema/releases/download/v0.0.1-rc1/noema-openkal.tar.gz`
- CN: none yet (no verified CN mirror)
- Checksums: `44a2bd27ffcbd7e3530d6e306b5516dc62fc8df59219f4a1150bb63dace87680` (verified from upstream `SHA256SUMS.txt` and downloaded bytes)
- Auto-update: no (initial rc release; upstream asset name is version-independent)

## Linking

The archive ships `openkal/noema-0.0.1-rc1.okb` containing both `x86_64/noema.oke` and `aarch64/noema.oke` plus `okb.json`. No host dynamic libraries or external `xim:okrun` dependency are declared because `xvm.add("noema", { file = "noema.okb", format = "ok" })` runs the bundle via the client's embedded `libokrun`.

## What the hooks do

- install: locates `noema-<version>.okb` inside the unpacked archive (`openkal/` or top-level) and places `noema.okb`, `web/`, `config/`, and `LICENSE` into `<install_dir>`.
- config: registers `noema` with `xvm.add("noema", { file = "noema.okb", format = "ok" })`.
- uninstall: calls `xvm.remove("noema")`.
- System impact: none (does not touch shell profiles, `PATH`, or system directories).

## Verification

- Verified `v0.0.1-rc1` archive SHA-256 matches `SHA256SUMS.txt`.
- Verified Lua syntax with `luac -p` and repository static scripts (`check-arch.sh`, `check-dep-namespace.sh`, `check-revision.sh`).
- Verified install, `noema version`, `noema status -c <install_dir>/config/noema.example.json`, reinstall no-op, and remove inside an isolated `XLINGS_HOME` on Linux `x86_64`.
- Not run locally: `macos`/`windows`/`aarch64` install and `pytest` (`pytest` not installed locally); CI will verify full checks on supported runners.

## Revision log

- 2026-12-29 — added at `0.0.1-rc1`: initial dual-arch openkal `.okb` package (`x86_64` + `aarch64`) with prebuilt `web/dist` and example config.
