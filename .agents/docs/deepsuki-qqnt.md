# deepsuki-qqnt

DeepSuki QQNT is an NTQQ protocol adapter and OneBot 11 server distributed as a dual-arch openkal `.okb` bundle. Provides the `deepsuki-qqnt` command (`status = "dev"`).

- Upstream: https://github.com/xiaojiang233/DeepSukiQQNT (AGPL-3.0-only)
- Namespace: `xim`
- Platforms: `linux` (`x86_64`, `aarch64`), `macosx` (`x86_64`, `aarch64`), `windows` (`x86_64`, `aarch64`) — single universal `.okb` archive

## Source

- Tier: upstream release
- GLOBAL: `https://github.com/xiaojiang233/DeepSukiQQNT/releases/download/v0.4.3/qqnt_onebot-openkal.tar.gz` (retains `0.4.2`, `0.4.1`)
- CN: none yet (no verified CN mirror)
- Checksums: taken from upstream `SHA256SUMS.txt` and verified against downloaded bytes (`a833016c7003da30d569fd53d5de584585ff4066a37cf1a2c2bb84c8ad1317b5` for `0.4.3`; `84f477d635511b7ea34fd57a436f7efd97e176f28e1ada7dfee2bef464f97ad5` for `0.4.2`; `f4f5b5ab0b452d1d2af96c7feb935236bdccc8031343be56c80362693cb87cb7` for `0.4.1`)
- Auto-update: no (upstream asset name is version-independent)

## Linking

The archive ships `openkal/deepsuki-qqnt-0.4.3.okb` containing both `x86_64/qqnt_onebot.oke` and `aarch64/qqnt_onebot.oke` plus `okb.json`. No host dynamic libraries or external `xim:okrun` dependency are declared because `xvm.add(..., { file = "deepsuki-qqnt.okb", format = "ok" })` runs the bundle via the client's embedded `libokrun`.

`0.4.3` and `0.4.2` state `min_client = "2026.12.26.1"`: their `libokrt.okso` imports `oki_at_end`, which the client's loader has from that release. An older client installs `0.4.1` when no version is named.

## What the hooks do

- install: locates `deepsuki-qqnt-<version>.okb` inside the unpacked archive (`openkal/` or top-level) and copies it to `<install_dir>/deepsuki-qqnt.okb`.
- config: registers `deepsuki-qqnt` with `xvm.add("deepsuki-qqnt", { file = "deepsuki-qqnt.okb", format = "ok" })`.
- uninstall: calls `xvm.remove("deepsuki-qqnt")`.
- System impact: none (does not touch shell profiles, `PATH`, or system directories).

## Verification

- Verified `v0.4.3` archive SHA-256 matches `SHA256SUMS.txt` and downloaded bytes.
- Verified archive layout via `tar -tzf` (`openkal/deepsuki-qqnt-0.4.3.okb`).
- Verified `okb.json` and `x86_64/libokrt.okso` `oki_*` symbols match `0.4.2` (`oki_at_end`, `oki_close`, `oki_containing`, `oki_each`, `oki_exit`, `oki_hold`).
- Verified Lua syntax with `luac -p` and repository static/lint scripts.
- Not run locally: isolated `XLINGS_HOME` install via `xlings` (CI verifies full lifecycle on supported runners).

## Revision log

- 2027-01-02 — bumped `latest` to `0.4.3` (retained `0.4.2`, `0.4.1`): numeric-IP DoH DNS fallback for Fake-IP, `mcpplibs.cmdline` 0.8.0 CLI upgrade with embedded skill docs, and C++26 module partition refactor for CLI tools.
- 2026-12-30 — bumped `latest` to `0.4.2` (retained `0.4.1`): file transfer/Highway/HTTP hardening, MP4/video/WebP/notice/group-file fixes, C ABI callbacks, and Milky v1.3 parity.
- 2026-12-26 — added at `0.4.1`: initial dual-arch openkal `.okb` package (`x86_64` + `aarch64`).
