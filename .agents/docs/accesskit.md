# accesskit

AccessKit's C bindings (accesskit-c), prebuilt: headers and libraries. Stable.

- Upstream: https://github.com/AccessKit/accesskit-c (MIT or Apache-2.0)
- Namespace: `xim` (kept by the official maintainers)
- Platforms: linux x86_64, macosx aarch64, windows x86_64. The archive also holds x86_64 macOS and arm64 Windows libraries, which nothing here uses yet; upstream publishes no Linux arm64.

## Source

- Tier: upstream release
- GLOBAL: `github.com/AccessKit/accesskit-c/releases/download/0.23.1/accesskit-c-0.23.1.zip`
- CN: gitcode `mcpp-res/accesskit`, the same bytes
- Auto-update: no (a new version is a reviewed change: the mcpp-index binding and its tests move with it)

## Linking

The Linux shared library needs libc (`xim:glibc`) and libgcc_s (`xim:gcc-runtime`). Consumers in mcpp-index and mwrap link the static library.

## What the hooks do

- install: moves the archive's wrapper directory into place
- config: registers the package as a group (a library, no commands)
- uninstall: removes that registration
- System impact: none

## Verification

`pytest tests/a/test_accesskit.py -m "static or isolation"`. mcpp 2026.12.27.3 on Linux x86_64 in a throwaway MCPP_HOME, with these recipes laid over the xim index: the mcpp-index binding and its test member compiled, linked and ran. Not run locally: macOS, Windows (CI).


## Revision log

- 2026-12-28 — added. Added 2026-12-28 with the distribution policy (`docs/specs/distribution-policy.md`): the binaries moved here from mcpp-index, which binds this payload. The bytes are the archives mcpp-index downloaded before: each sha256 below was checked again on a fresh download and is unchanged.
