# paddle-inference

Paddle Inference, the official CPU C++ SDK. Stable.

- Upstream: https://github.com/PaddlePaddle/Paddle (Apache-2.0; third-party libraries under `third_party/`)
- Namespace: `xim` (kept by the official maintainers)
- Platforms: linux x86_64 only (the SDK this is: gcc8.2, AVX, MKL)

## Source

- Tier: upstream release
- GLOBAL: `paddle-inference-lib.bj.bcebos.com/3.3.1/cxx_c/Linux/CPU/gcc8.2_avx_mkl/paddle_inference.tgz`
- CN: gitcode `mcpp-res/paddle-inference`, the same bytes
- Auto-update: no (a new version is a reviewed change: the mcpp-index binding and its tests move with it)

## Linking

Needs libc and the stubs glibc 2.34 merged (`xim:glibc`), libstdc++, libgcc_s and libgomp (`xim:gcc-runtime`; `libcommon.so` and `libdnnl.so.3` need libgomp). Every library gets RUNPATH=$ORIGIN and the automatic ELF pass is skipped, so one directory resolves the closure.

## What the hooks do

- install: adds `#include <cstdint>` to `paddle_api.h` (GCC 13+); links the gcc-runtime libraries and the glibc stubs into `paddle/lib`; copies the bundled mklml, oneDNN, OpenVINO and oneTBB libraries there; runs `patchelf --set-rpath '$ORIGIN'` (build dependency)
- config: registers the package as a group (a library, no commands)
- uninstall: removes that registration
- System impact: none

## Verification

`pytest tests/p/test_paddle_inference.py -m "static or isolation"`. mcpp 2026.12.27.3 on Linux x86_64 in a throwaway MCPP_HOME, with these recipes laid over the xim index: the mcpp-index binding and its test member compiled, linked and ran; `ldd` of the installed library reports nothing missing.


## Revision log

- 2026-12-28 — added. Added 2026-12-28 with the distribution policy (`docs/specs/distribution-policy.md`): the binaries moved here from mcpp-index, which binds this payload. The bytes are the archives mcpp-index downloaded before: each sha256 below was checked again on a fresh download and is unchanged.
