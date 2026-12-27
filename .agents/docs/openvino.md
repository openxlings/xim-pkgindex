# openvino

OpenVINO, Intel's inference runtime: the official C/C++ toolkit archive. Stable.

- Upstream: https://github.com/openvinotoolkit/openvino (headers Apache-2.0; binaries under Intel's OpenVINO Distribution License (`docs/licensing/`))
- Namespace: `xim` (kept by the official maintainers)
- Platforms: linux x86_64, windows x86_64. macOS is not listed: the host's downloader does not trust the certificate chain of storage.openvinotoolkit.org there.

## Source

- Tier: upstream release
- GLOBAL: `storage.openvinotoolkit.org/repositories/openvino/packages/2026.5.1/<os>/openvino_toolkit_...`
- CN: none (the archive had none before)
- Auto-update: no (a new version is a reviewed change: the mcpp-index binding and its tests move with it)

## Linking

libc (`xim:glibc`); libstdc++ and libgcc_s come from the loading program (`xim:gcc-runtime`). The GPU and NPU plugins need the host's libOpenCL.so.1 and libze_loader.so.1: accelerator drivers belong to the machine.

## What the hooks do

- install (linux): skips the automatic ELF pass, copies the bundled oneTBB beside libopenvino, links the IR frontend's unversioned name, sets DT_RPATH=$ORIGIN with `patchelf` (build dependency)
- install (windows): one line of `core/except.hpp` is made to compile under C++23
- config: registers the package as a group (a library, no commands)
- uninstall: removes that registration
- System impact: none

## Verification

`pytest tests/o/test_openvino.py -m "static or isolation"`. mcpp 2026.12.27.3 on Linux x86_64 in a throwaway MCPP_HOME, with these recipes laid over the xim index: the mcpp-index binding and its test member compiled, linked and ran (CPU inference), also after `mcpp pack` with the store moved away. Not run locally: Windows (CI), the GPU and NPU plugins.


## Revision log

- 2026-12-28 — added. Added 2026-12-28 with the distribution policy (`docs/specs/distribution-policy.md`): the binaries moved here from mcpp-index, which binds this payload. The bytes are the archives mcpp-index downloaded before: each sha256 below was checked again on a fresh download and is unchanged.
