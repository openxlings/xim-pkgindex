# onnxruntime

ONNX Runtime, the official CPU C/C++ SDK. Stable.

- Upstream: https://github.com/microsoft/onnxruntime (MIT; `ThirdPartyNotices.txt` in the payload)
- Namespace: `xim` (kept by the official maintainers)
- Platforms: linux x86_64, macosx aarch64, windows x86_64

## Source

- Tier: upstream release
- GLOBAL: `github.com/microsoft/onnxruntime/releases/download/v1.25.1/onnxruntime-<os>-<arch>-1.25.1.{tgz,zip}`
- CN: gitcode `mcpp-res/onnxruntime-cpu-sdk`, the same bytes
- Auto-update: no (a new version is a reviewed change: the mcpp-index binding and its tests move with it)

## Linking

Linux `libonnxruntime.so` needs libc, libdl, libm, libpthread, librt (`xim:glibc`) and libstdc++, libgcc_s (`xim:gcc-runtime`). It carries RUNPATH=$ORIGIN, so the runtime libraries are linked into `lib/`.

## What the hooks do

- install: moves the wrapper directory into place; on Linux links libstdc++, libgcc_s (gcc-runtime) and the libdl/librt/libpthread stubs (glibc) into `lib/`
- config: registers the package as a group (a library, no commands)
- uninstall: removes that registration
- System impact: none

## Verification

`pytest tests/o/test_onnxruntime.py -m "static or isolation"`. mcpp 2026.12.27.3 on Linux x86_64 in a throwaway MCPP_HOME, with these recipes laid over the xim index: the mcpp-index binding and its test member compiled, linked and ran, also after `mcpp pack` with the store moved away. Not run locally: macOS, Windows (CI).


## Revision log

- 2026-12-28 — added. Added 2026-12-28 with the distribution policy (`docs/specs/distribution-policy.md`): the binaries moved here from mcpp-index, which binds this payload. The bytes are the archives mcpp-index downloaded before: each sha256 below was checked again on a fresh download and is unchanged.
