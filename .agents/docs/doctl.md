# doctl

Official command line interface for the DigitalOcean API; provides `doctl`, `status = "stable"`.

- Upstream: https://github.com/digitalocean/doctl (Apache-2.0)
- Namespace: `digitalocean` (the upstream's owner, who produced the binaries)
- Platforms: `linux` (`x86_64`, `aarch64`), `macosx` (`x86_64`, `aarch64`), `windows` (`x86_64`, `aarch64`). Upstream also publishes `linux-386` and `windows-386`, which are outside xlings' `archs` matrix.

## Source

- Tier: upstream release (`https://github.com/digitalocean/doctl/releases`)
- GLOBAL: `https://github.com/digitalocean/doctl/releases/download/v${version}/doctl-${version}-<os>-${arch_alias}.<ext>` (`linux`/`darwin` `.tar.gz`, `windows` `.zip`)
- CN: none (no verified CN mirror; clients fall back to `GLOBAL`).
- Checksums: taken from upstream `doctl-2.20.0-checksums.sha256`; `linux/x86_64` archive verified locally via `sha256sum`.
- Auto-update: yes (`extensions.autoupdate` using `${tag}` and `${version}` across all six platform/arch targets).

## Linking

- Linux (`x86_64`): statically linked Go ELF executable (`readelf -d`: no `DT_NEEDED`/`RPATH`/`RUNPATH`; `readelf -l`: no `PT_INTERP`). Zero `runtime` dependencies declared.
- Linux (`aarch64`), macOS (`x86_64`, `aarch64`), Windows (`x86_64`, `aarch64`): official release archives; not executed locally on this host.

## What the hooks do

- install: upstream archives are flat at root (single `doctl` / `doctl.exe` binary, no wrapper directory and no `LICENSE`). Extracts directly into `pkginfo.install_dir()` (`tar -xzf` + `chmod +x` on POSIX; `libs/payload.lua` `payload.unpack{}` on Windows, with pre-extracted fallback) and asserts `doctl`/`doctl.exe` via `payload.require`.
- config: registers `doctl` via `xvm.add("doctl", { bindir = pkginfo.install_dir() })`.
- uninstall: removes `doctl` via `xvm.remove("doctl")`.
- System impact: none outside `$XLINGS_HOME`.

## Verification

- Verified locally (Linux `x86_64`), in an isolated `XLINGS_HOME`:
  - All six recipe digests match upstream `doctl-2.20.0-checksums.sha256`. The downloaded `doctl-2.20.0-linux-amd64.tar.gz` matches its digest and contains only `doctl`.
  - Installed binary is a static Go ELF (`readelf -d` has no dynamic section; `readelf -l` has no `PT_INTERP`).
  - `xlings config --add-xpkg`, `search`, `install local:doctl@2.20.0 -y`, a second install (already installed), `list`, `remove -y` (shim gone), a second remove (nothing to remove), and `config --remove-xpkg`.
  - Shim `doctl version` reports `doctl version 2.20.0-release` (commit `eb501e69`).
  - `doctl --config <tmp>/config.yaml --api-url http://127.0.0.1:<port> --access-token test-token account get --output json` returns the mocked account JSON with exit code 0.
  - `pytest tests/d/test_doctl.py -v`: 20 passed (static, index, isolation, lifecycle, verify).
  - `check-revision.sh`, `check-dep-namespace.sh`, `check-arch.sh`, and `python3 tools/xpkg_ci.py inspect --only doctl` passed.
- Not run locally: live installs on `linux/aarch64`, `macosx` (`x86_64`, `aarch64`), and `windows` (`x86_64`, `aarch64`). CI covers those.

## Revision log

- 2026-12-26 — added at `2.20.0`: initial `spec = "2"` recipe covering Linux (`x86_64`, `aarch64`), macOS (`x86_64`, `aarch64`), and Windows (`x86_64`, `aarch64`), closing `#1776`.
