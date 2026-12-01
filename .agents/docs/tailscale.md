# tailscale

Stable Tailscale mesh VPN tools: `tailscale` and `tailscaled`. The package does not
install or start a service, log in, or configure networking.

- Upstream: https://github.com/tailscale/tailscale (BSD-3-Clause).
- Namespace: `xim` (unmodified vendor archives).
- Platforms: Linux x86_64 and aarch64. The vendor's macOS downloads require an
  application/System Extension under `/Applications`; Windows downloads are
  installers. Those system-wide integration paths are deliberately not packaged.
  Other vendor Linux targets (32-bit, MIPS, RISC-V) are outside this desktop matrix.

## Source

- Tier 1: official vendor stable package server, https://pkgs.tailscale.com/stable/.
- Version 1.104.7 is the vendor stable JSON API's `Version`; its `Tarballs` map
  lists both assets. GitHub release v1.104.7 has no downloadable assets.
- GLOBAL: `https://pkgs.tailscale.com/stable/tailscale_${version}_${arch_alias}.tgz`.
- CN: none verified; `ci = { mirror = true }` opts into post-merge mirroring.
- Checksums: vendor `<asset>.sha256` sidecars, matched to complete downloaded bytes:
  - amd64: `e56693ff74a64f2591b7e819c280635a100aae1ddfb0ef058fcd052b7cd8d16c`
  - arm64: `d6bed2720310b328b861f943d7b4016c5358a9bad60575eb51e8143b79068484`
- Auto-update: manual. GitHub releases carry no binaries; the vendor's stable JSON
  API is the authoritative version/matrix source, not a supported GitHub asset or
  Sparkle feed. Recheck that API, both sidecars, and both archive payloads when bumping.

## Linking

`file` reports both executables in both archives as statically linked ELF files;
`readelf -d` reports no dynamic section for all four. No runtime/build dependencies
are needed. Real VPN connections still need the host network and explicit user setup;
normal kernel-TUN operation can require privileges. No such setup is performed here.

## What the hooks do

- install: move the archive's exact wrapper directory into the package directory;
  assert both executables and all four bundled systemd reference files.
- installed: check that same complete file set, not just a directory.
- config: register `tailscale` and `tailscaled` through xvm.
- uninstall: remove both registrations. No service or networking command is run.
- Preserve the complete archive, including inactive `systemd/` examples. These
  tarballs contain no standalone license file; the preserved `tailscale licenses`
  command identifies the official third-party license page.
- System impact: none from hooks outside xlings-owned package/registration state.

## Verification

Local acceptance targets Linux x86_64 with xlings 2026.11.23.1. Commands:

```sh
pytest tests/t/test_tailscale.py -m 'static or isolation or index' -v
pytest tests/t/test_tailscale.py -m 'lifecycle or verify' -v
```

Run in a disposable `XLINGS_HOME`, register the local recipe, copy the index's
shared libs into the local overlay, and use the client-created subos shims.
The functional test launches only a temporary userspace daemon with an in-memory
state, private socket/state directory, private HOME/XDG directories, log uploads
disabled, and host syspolicy loading disabled. It checks JSON `NeedsLogin` status
without authentication or assigned addresses, then terminates the process.
Direct acceptance also covers repeat install, repeat remove, actual payload files,
and absence of both registrations/shims after removal. Verified official archives
can warm only this disposable home's archive cache for network-independent installs.

The aarch64 archive was downloaded, hashed, listed, and inspected with `readelf`,
not executed (no native runner). No authenticated VPN, TUN, exit-node, routing,
service integration, macOS, or Windows functionality is claimed as tested.

## Revision log

- 2026-11-30 — added at 1.104.7; standalone Linux tools, no service activation.
