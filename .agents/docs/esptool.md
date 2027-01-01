# esptool

Espressif's serial utility: commands `esptool`, `esp_rfc2217_server`, `espsecure`. Status: stable.

- Upstream: https://github.com/espressif/esptool (GPL-2.0-or-later)
- Namespace: `xim`
- Platforms: linux x86_64/aarch64, macosx x86_64/aarch64, windows x86_64. Upstream also publishes
  linux armv7, which the index does not serve.
- Beside `espflash`: espflash 4.7.0 loads into memory too (`flash --ram`) but takes a serial port
  of this machine only; esptool takes `rfc2217://host:port` as well, and shares a port with
  `esp_rfc2217_server`, which listens on every address without authentication.
- `espefuse` is in the payload and not registered: what it burns cannot be undone.

## Source

- Tier: upstream release, as published
- GLOBAL: `https://github.com/espressif/esptool/releases/download/v<version>/esptool-v<version>-<target>.<tar.gz|zip>`
- CN: `https://gitcode.com/xlings-res-3/esptool/releases/download/<version>/esptool-v<version>-<target>.<tar.gz|zip>` (a GitCode shard org: `xlings-res` is at its project cap, `tools/mirror_orgs.py`); the same bytes.
  Being GPL, the release holds upstream's archive of the tag too, `esptool-v<version>-source.tar.gz`
- Checksums: the release's asset digests; all five archives were downloaded and hashed, and agreed
- Auto-update: no (added by hand)

## Linking

PyInstaller one-file executables. Linux: dynamic glibc, DT_NEEDED `libz.so.1` and glibc's
libraries; `xim:glibc`, `xim:zlib`. The programs run after xlings has rewritten their loader and
run path. macOS links libSystem and the system's libz. Windows imports Windows' DLLs only.

## What the hooks do

- install: moves the programs into `bin/`
- config: registers the three commands
- uninstall: removes them
- System impact: none. Each start unpacks into the temporary directory. Access to the serial port
  is the user's to arrange.

## Verification

linux x86_64, isolated home: `esptool version`; `esptool --chip esp32s3 elf2image` and
`esptool image-info` on a small Xtensa program; `esp_rfc2217_server --help`; an `rfc2217://` port
with nothing listening is refused by the connection. Under `LD_DEBUG=libs` no library came from
outside the home. No serial port was opened. Other hosts: hashes and imports only; not run.

## Revision log

- 2027-01-02 — added at 5.7.0.
- 2027-01-02 — CN added on GitCode, with the source of v5.7.0 beside the five archives, each file
  with its `.sha256`; `ci.mirror` removed; `revision` 1, `floor` 0.
