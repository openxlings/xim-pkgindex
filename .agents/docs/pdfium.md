# pdfium

PDFium, Chromium's PDF library: shared library and headers. Stable.

- Upstream: https://pdfium.googlesource.com/pdfium/, built by https://github.com/bblanchon/pdfium-binaries (BSD-3-Clause, Apache-2.0; third-party licences in `licenses/`)
- Namespace: `xim` (kept by the official maintainers)
- Platforms: linux x86_64, macosx aarch64, windows x86_64. Upstream publishes other targets; only these are used and tested.

## Source

- Tier: well-known third-party release (PDFium publishes no release archive)
- GLOBAL: `github.com/bblanchon/pdfium-binaries/releases/download/chromium/8165/pdfium-<os>-<arch>.tgz`
- CN: gitcode `mcpp-res/pdfium`, the same bytes
- Auto-update: no (a new version is a reviewed change: the mcpp-index binding and its tests move with it)

## Linking

Linux `libpdfium.so` needs libc, libm, libpthread (`xim:glibc`) and libgcc_s (`xim:gcc-runtime`), measured with `readelf -d`. macOS and Windows use the system runtime.

## What the hooks do

- install: extracts the flat archive into the payload directory alone
- config: registers the package as a group (a library, no commands)
- uninstall: removes that registration
- System impact: none

## Verification

`pytest tests/p/test_pdfium.py -m "static or isolation"`. mcpp 2026.12.27.3 on Linux x86_64 in a throwaway MCPP_HOME, with these recipes laid over the xim index: the mcpp-index binding and its test member compiled, linked and ran (PDF round trip), also after `mcpp pack` with the store moved away. Not run locally: macOS, Windows, `xlings install` on its own (CI).


## Revision log

- 2026-12-28 — added. Added 2026-12-28 with the distribution policy (`docs/specs/distribution-policy.md`): the binaries moved here from mcpp-index, which binds this payload. The bytes are the archives mcpp-index downloaded before: each sha256 below was checked again on a fresh download and is unchanged.
