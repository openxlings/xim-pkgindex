# espflash

Writes firmware to Espressif chips over a serial port; command `espflash`. Status: stable.

- Upstream: https://github.com/esp-rs/espflash (Apache-2.0 or MIT)
- Namespace: `xim`
- Platforms: linux x86_64/aarch64, macosx x86_64/aarch64, windows x86_64. Upstream publishes no
  win32-arm64 asset.

## Source

- Tier: upstream release
- GLOBAL: `https://github.com/esp-rs/espflash/releases/download/v<version>/espflash-<triple>.zip`
- CN: `https://gitcode.com/xlings-res-1/espflash/releases/download/<version>/espflash-<triple>.zip` (a GitCode shard org: `xlings-res` is at its project cap, `tools/mirror_orgs.py`); the same bytes
- Checksums: the release's asset digests; every asset was downloaded and hashed, and agreed
- Auto-update: yes (`extensions.autoupdate`)

## Linking

Linux takes the musl builds (static), so no dependency. macOS links libSystem, libobjc, libiconv
and system frameworks. Windows imports `VCRUNTIME140.dll`: `xim:vcruntime`, copied beside the program.

## What the hooks do

- install: moves the one program of the zip into `bin/`
- config: registers `espflash`
- uninstall: removes it
- System impact: none. Access to the serial port is the user's to arrange.

## Verification

linux x86_64: installed in an isolated home, `espflash --version` answers 4.7.0. No serial port was
opened and no board was written. Other hosts: the archives were hashed and their imports read;
not run.

## Revision log

- 2027-01-02 — added at 4.7.0.
- 2027-01-02 — CN added on GitCode, each zip with its `.sha256`; `ci.mirror` removed;
  `revision` 1, `floor` 0.
