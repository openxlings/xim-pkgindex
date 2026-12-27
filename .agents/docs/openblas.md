# openblas

OpenBLAS, the official Windows x64 build: DLL, import library, headers. Stable.

- Upstream: https://github.com/OpenMathLib/OpenBLAS (BSD-3-Clause)
- Namespace: `xim` (kept by the official maintainers)
- Platforms: windows x86_64 only: elsewhere OpenBLAS is built from source by the packages that need it.

## Source

- Tier: upstream release
- GLOBAL: `github.com/OpenMathLib/OpenBLAS/releases/download/v0.3.33/OpenBLAS-0.3.33-x64.zip`
- CN: gitcode `mcpp-res/openblas`, the same bytes
- Auto-update: no (a new version is a reviewed change: the mcpp-index binding and its tests move with it)

## Linking

A PE library; it imports the Windows runtime only.

## What the hooks do

- install: extracts the zip (no root directory) into the payload directory
- config: registers the package as a group (a library, no commands)
- uninstall: removes that registration
- System impact: none

## Verification

`pytest tests/o/test_openblas.py -m "static or isolation"`. Not run locally: there is no Windows host here; the install and the file checks run in CI.


## Revision log

- 2026-12-28 — added. Added 2026-12-28 with the distribution policy (`docs/specs/distribution-policy.md`): the binaries moved here from mcpp-index, which binds this payload. The bytes are the archives mcpp-index downloaded before: each sha256 below was checked again on a fresh download and is unchanged.
