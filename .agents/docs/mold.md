# mold

Modern high-speed linker rewritten in Rust. Provides `mold` and `ld.mold` (stable).

- Upstream: https://github.com/rui314/mold (MIT)
- Namespace: `rui314` (the upstream's owner, who produced the binaries)
- Platforms: `linux` (`x86_64`, `aarch64`), `macosx` (`aarch64`). `macosx/x86_64` is not published upstream; `windows/x86_64` is omitted until verified on a Windows runner.

## Source

- Tier: upstream release (`rui314/mold` GitHub Releases)
- GLOBAL: `https://github.com/rui314/mold/releases/download/v${version}/mold-${version}-${arch_alias}-linux.tar.gz` (and `arm64-macos.tar.gz` on macOS)
- CN: none yet (`ci = { mirror = true }` marks it eligible for a maintainer's `xlings-res` copy)
- Checksums: GitHub Release API digests for `v3.1.0`, verified by downloading all three tarballs and running `sha256sum` locally (exact match).
- Auto-update: yes (`extensions.autoupdate`, GLOBAL only)

## Linking

- Upstream's `*-linux-musl` tarball is **not** static: `readelf -d` shows `INTERP /lib/ld-musl-x86_64.so.1` and `NEEDED libgcc_s.so.1, libc.musl-x86_64.so.1`. It fails to execute on glibc hosts without musl.
- Therefore Linux uses the GNU/glibc tarballs:
  - `x86_64`: `NEEDED libgcc_s.so.1, librt.so.1, libpthread.so.0, libdl.so.2, libc.so.6, ld-linux-x86-64.so.2`
  - `aarch64`: `NEEDED libgcc_s.so.1, libpthread.so.0, libdl.so.2, libc.so.6`
  - Declares `deps.runtime = { "xim:glibc@>=2.39", "xim:gcc-runtime@15.1.0" }` on `linux`.

## What the hooks do

- `install`: moves the unpacked tarball directory into `pkginfo.install_dir()` and checks `bin/mold` and `bin/ld.mold`.
- `config`: registers `mold` and `ld.mold` via `xvm.add(..., { bindir = pkginfo.install_dir() .. "/bin" })`.
- `uninstall`: removes `mold` and `ld.mold` via `xvm.remove(...)`.
- System impact: none outside the package install directory and xvm shims.

## Known tool issue (`xlings 2026.12.20.2`)

- `subos/default/.xlings.json` registers `"ld.mold"` correctly, and running `<install_dir>/bin/ld.mold --version` prints `mold 3.1.0`.
- However, invoking `subos/current/bin/ld.mold --version` (or `gcc -fuse-ld=mold`) through the shim truncates `ld.mold` to `ld`, creating `shim-records/ld.json` with `"name": "ld", "file": "", "fallback": true` and falling back to host `GNU ld`.
- Until `xlings` fixes dotted shim resolution, `mold -run gcc ...` invokes `mold 3.1.0` directly via the `mold` shim.

## Verification

- Downloaded `mold-3.1.0-x86_64-linux.tar.gz`, `mold-3.1.0-aarch64-linux.tar.gz`, and `mold-3.1.0-arm64-macos.tar.gz`; verified SHA-256 checksums and archive layout.
- On `linux/x86_64` with `xlings 2026.12.20.2` in an isolated `XLINGS_HOME`:
  - Ran `config --add-xpkg`, `search`, `install mold@3.1.0 -y` (auto-pulled `xim:glibc@2.44.3`, `xim:patchelf@0.18.0`, `xim:gcc-runtime@15.1.0` and patched `RPATH`), `mold --version`, `mold -run gcc -Wl,--version`, `list`, idempotent re-install, `remove`, shim-leftover check, idempotent re-remove, and `config --remove-xpkg`.
  - Direct `<install_dir>/bin/ld.mold --version` succeeded (`mold 3.1.0`); shim `ld.mold` hit the dotted-name fallback bug described above.
- Ran `pytest tests/m/test_mold.py -m "static or isolation" -v` (13 passed) and `check-revision.sh`, `check-dep-namespace.sh`, `check-arch.sh` (all PASS).
- Not run: `macosx/aarch64` runtime execution, `linux/aarch64` runtime execution, and `windows/x86_64` packaging.

## Revision log

- 2026-12-26 — added at `3.1.0`: used glibc tarballs on Linux because upstream musl tarball is dynamically linked against `ld-musl`; recorded `xlings 2026.12.20.2` dotted shim truncation bug affecting `ld.mold`.
