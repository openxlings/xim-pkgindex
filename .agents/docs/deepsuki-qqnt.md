# deepsuki-qqnt

DeepSuki QQNT is an NTQQ protocol adapter and OneBot 11 server distributed as a dual-arch openkal `.okb` bundle. Provides the `deepsuki-qqnt` command (`status = "dev"`).

- Upstream: https://github.com/xiaojiang233/DeepSukiQQNT (AGPL-3.0-only)
- Namespace: `xim`
- Platforms: `linux` (`x86_64`, `aarch64`), `macosx` (`x86_64`, `aarch64`), `windows` (`x86_64`, `aarch64`) — single universal `.okb` archive

## Source

- Tier: upstream release
- GLOBAL: `https://github.com/xiaojiang233/DeepSukiQQNT/releases/download/v0.4.1/qqnt_onebot-openkal.tar.gz`
- CN: none yet (no verified CN mirror)
- Checksums: taken from upstream `SHA256SUMS.txt` and verified against downloaded bytes (`f4f5b5ab0b452d1d2af96c7feb935236bdccc8031343be56c80362693cb87cb7`)
- Auto-update: no (initial addition; upstream asset name is version-independent)

## Linking

The archive ships `openkal/deepsuki-qqnt-0.4.1.okb` containing both `x86_64/qqnt_onebot.oke` and `aarch64/qqnt_onebot.oke` plus `okb.json`. No host dynamic libraries or external `xim:okrun` dependency are declared because `xvm.add(..., { file = "deepsuki-qqnt.okb", format = "ok" })` runs the bundle via the client's embedded `libokrun`.

## What the hooks do

- install: locates `deepsuki-qqnt-<version>.okb` inside the unpacked archive (`openkal/` or top-level) and copies it to `<install_dir>/deepsuki-qqnt.okb`.
- config: registers `deepsuki-qqnt` with `xvm.add("deepsuki-qqnt", { file = "deepsuki-qqnt.okb", format = "ok" })`.
- uninstall: calls `xvm.remove("deepsuki-qqnt")`.
- System impact: none (does not touch shell profiles, `PATH`, or system directories).

## Verification

- Verified `v0.4.1` archive SHA-256 matches `SHA256SUMS.txt`.
- Verified archive layout via `tar -tzf` (`openkal/deepsuki-qqnt-0.4.1.okb`).
- Verified Lua syntax with `luac -p` and repository static/lint scripts.
- Not run locally: isolated `XLINGS_HOME` install via `xlings` (`xlings` is not installed in this environment); CI will verify full lifecycle on supported runners.

## Revision log

- 2026-12-26 — added at `0.4.1`: initial dual-arch openkal `.okb` package (`x86_64` + `aarch64`).
