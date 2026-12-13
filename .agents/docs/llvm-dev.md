# llvm-dev

LLVM and Clang as a **development kit**: what a program that links LLVM or Clang as a library
builds against. `status = "dev"`, no programs (it reaches its tools by payload path, because
`llvm` and `llvm-tools` own the `clang` and `llvm-config` shim names).

- Upstream: https://github.com/llvm/llvm-project (Apache-2.0 WITH LLVM-exception)
- Namespace: `xim`
- Platforms: linux x86_64 only
- Two kinds of payload live under this name, told apart by version:
  - **22.1.8, 23.1.3**: the kit (below).
  - **20.1.7.1**: mesa's clc bundle, the kit plus SPIRV-LLVM-Translator and libclc. Frozen: mesa
    26.2.8 is pinned to LLVM 20.1 (`libllvm@20.1.7`), and the bundle moves when that pin does.

## The LLVM line

| package | what it is | source |
|---|---|---|
| `llvm`, `llvm-tools` | the toolchain and the editor tools | a carve of upstream's release (statically linked tools, no headers, no `libLLVM`) |
| `libllvm` | `libLLVM.so`, the run-time library | built from source, shared |
| `llvm-dev` | the kit: headers, `lib/cmake/llvm` and `clang`, `llvm-config`, `libLLVM`, `libclang-cpp`; X86, AMDGPU, SPIRV | built from source, shared, **one build with `libllvm`** |

Rules the line follows (the reasons are measured, not taste):

- **One flavour of LLVM per version for programs that link it: the shared one.** A kit of static
  archives cannot be linked beside a process that loads `libLLVM.so` (two copies of LLVM's
  command-line registry), which is what mesa's `-Dshared-llvm=enabled` does. The toolchain
  `llvm` package is a different thing and is no source for the kit.
- **The kit and the library are one build.** libLLVM's SONAME is `libLLVM.so.<major>.<minor>` and
  its symbols carry `@LLVM_<major>.<minor>`: the pair of one version is ABI-locked. The build
  makes both (`graphics/build-llvm-family.sh`); the library is byte-identical to the one in the kit.
- **Version = the upstream version** (`22.1.8`). Spec 2 creates no packaging versions (the fourth
  segment of `20.1.7.1` is not a convention to follow); a rebuild is a `revision`.
- **Locking.** Programs that link LLVM lock the exact version of `libllvm` they were built
  against (as mesa does: the ABI is exact). Floors (`>=`) are for what is genuinely backward
  compatible: glibc and gcc-runtime. The unit of ABI compatibility is major.minor.

## The kit as the base for what comes next

The published kit is the complete `ninja install` tree and is **not pruned**: its static
archives stay because `LLVMExports.cmake` refers to every one of them. So it is also the backup
of the long part of the build, and there is no separate bundle for it. What later work needs from
LLVM it takes from the kit, not from another compile of LLVM:

- `libllvm` for a version: `cp -a lib/libLLVM.so*` out of the kit (`build-llvm-family.sh` already
  makes this tarball; it is not published yet because no consumer asks for 22 or 23).
- SPIRV-LLVM-Translator and libclc are built *against* the kit (`LLVM_DIR`, its `clang`),
  minutes instead of an hour. They are not in the kit and not offered for 22 or 23: nothing asks.
- A later payload derived from the published kit records its digest in `tools/res/inputs.txt`
  (the way `llvm-windows-x86_64` and `mingw-w64-sysroot` are recorded) and does not rebuild.

When translator and libclc arrive they are their own packages (`spirv-llvm-translator`, `libclc`),
each locked to the exact `llvm-dev` of its version. The loader reads `deps` at platform level only
(libxpkg's `PlatformResource`, the per-version record, has no `deps` field), so an exact lock per
version needs either one package per LLVM major or per-version `deps` in the client: an open decision,
recorded here so the first consumer does not rediscover it. LLVM 23 installs no `libclc.pc`
(libclc is a per-target runtime there), so a `libclc` package would exist for 20 and 22 only.

## Source

- Tier: the project's own source release, built by us. The source is
  `llvm-project-<v>.src.tar.xz` of `llvmorg-<v>`; its sha256 is in `tools/res/inputs.txt` and
  equals the digest GitHub records for that release asset.
- GLOBAL: `https://github.com/xlings-res/llvm-dev/releases/download/<v>/llvm-dev-<v>-linux-x86_64.tar.gz`
- CN: the same path on `gitcode.com/xlings-res/llvm-dev`, byte-identical (read back and compared).
- Checksums: the xpkg's digests equal the `.sha256` sidecars of both hosts.
- Auto-update: the existing `extensions.autoupdate` (sidecar-verified, GLOBAL and CN required).

## Linking

Dynamic glibc. Measured on the payload (`readelf -V`, every ELF file):

| | 22.1.8 | 23.1.3 |
|---|---|---|
| newest `GLIBC_` | `GLIBC_2.44` | `GLIBC_2.44` |
| newest `GLIBCXX_` / `CXXABI_` / `GCC_` | `GLIBCXX_3.4.30` / `CXXABI_1.3.13` / `GCC_3.4` | `GLIBCXX_3.4.30` / `CXXABI_1.3.13` / `GCC_3.4` |

`deps = { "xim:gcc-runtime@>=15", "xim:glibc@>=2.44" }`. The glibc floor is `cosh` and `sinh`
at `GLIBC_2.44`, imported by `libLLVM.so`. `deps` is per platform, so the floor of the newest
payload is the platform's: 20.1.7.1 (2.38 when it was built) resolves glibc 2.44 as well, which
is what its only consumer, the mesa build's SubOS, has. The 20.1.7.1 asset is untouched.
`DT_NEEDED` is `libstdc++`, `libgcc_s`, `libc`, `libm` and the loader, plus the kit's own
`libLLVM` and `libclang-cpp`, found through the payload's `$ORIGIN/../lib` rpath.

## What the hooks do

- install: moves the extracted payload to the install directory, `selfcontain.seal`, then asserts
  by name what a consumer asks for: for the kit `bin/llvm-config`, `lib/libLLVM.so`,
  `lib/libclang-cpp.so`, `lib/cmake/llvm/LLVMConfig.cmake`, `lib/cmake/clang/ClangConfig.cmake`,
  `include/llvm/IR/Module.h`, `include/clang/Basic/Version.h`; for 20.x the translator and
  `libclc.pc` (which is also relocated). The two are told apart by version, not by a setting.
- config: `xvm.add("llvm-dev")`, a release anchor with no shim.
- uninstall: `xvm.remove`.
- System impact: none outside the package's own directory.

## Reproduce

```bash
# the resource factory (CI: res-build, `only=llvm-dev@22.1.8`):
bash tools/res/build.sh llvm-dev 22.1.8 out
# or the script itself, in an xlings SubOS holding gcc 15.1.0, cmake, ninja, python, patchelf:
XLINGS_GFX_SUBOS=<subos> XLINGS_GFX_WORK=<work> bash tools/res/graphics/build-llvm-family.sh 22.1.8
```

It needs about 30 GB free, gcc **15.x** (16.1.0 ICEs on `AMDGPUAsmParser.cpp`), and it refuses a
source whose digest is not in `tools/res/inputs.txt`. `XLINGS_GFX_REUSE_BUILD=1` keeps a finished
build tree and re-runs only the install and the packaging. The payload carries
`README.provenance` (source digest, configuration, toolchain versions, the newest symbol
versions). Build-machine paths are removed in three steps and the last one is a gate:
rpath entries that are not `$ORIGIN` are dropped, `scrub-builder-paths.py` re-points `PT_INTERP`
at the standard loader, and `neutralize-build-paths.py` rewrites the source and build directories
that `llvm-config` records, without moving a byte; then the scrub fails the build if any file
still names the machine.

## Verification

Linux x86_64, 2026-12-14. The two kits were built by `build-llvm-family.sh` in an xlings SubOS
(xlings 2026.12.5.2, gcc 15.1.0, cmake 4.5.1, ninja 1.12.1, glibc 2.44.3), natively: the Docker
daemon of the machine was not running, so `tools/res/build.sh llvm-dev` (the factory path wired in
this change) was **not run**; CI's `res-build` with `only=llvm-dev@<version>` is its check.

| asset | sha256 |
|---|---|
| `llvm-dev-22.1.8-linux-x86_64.tar.gz` (231 MB) | `bacd996f8dc4fe60cb0d17d3c719b19c4dfaa847605715fbe35b6889eccb47af` |
| `llvm-dev-23.1.3-linux-x86_64.tar.gz` (236 MB) | `a164433e3cfef68a2c925f4d1b414803ee94a043da23bcfbf37fb96c7ed9b24f` |

Published to `github.com/xlings-res/llvm-dev` and `gitcode.com/xlings-res/llvm-dev` (tags `22.1.8`,
`23.1.3`, each with a `.sha256` sidecar) with gitany; both hosts were downloaded again and are
byte-identical to the build's output. In fresh isolated homes, from the published assets:

- `xlings install llvm-dev` resolves `latest` to 22.1.8 and installs glibc 2.44.3, gcc-runtime and
  the kit; `23.1.3` installs beside it; the CN mirror setting installs 22.1.8 from GitCode with the
  same digest. Remove leaves nothing, a second remove is a clean no-op, a second install says
  "already installed". 20.1.7.1 still installs with the new hook and its `libclc.pc` is relocated.
- With no environment: `llvm-config --version`, `--targets-built` (`X86 AMDGPU SPIRV`),
  `--has-rtti` (`YES`), `--shared-mode` (`shared`), `clang --version` report the version.
- A CMake program doing `find_package(LLVM CONFIG)` and `find_package(Clang CONFIG)` and linking
  `LLVM` and `clang-cpp` configures, links and runs against each kit: it looks up the x86-64,
  AMDGPU and SPIRV targets and parses a function with `clang::tooling`.
- Every file of both archives was scanned: no build directory, home, user or host name; every ELF
  file has `RUNPATH` `$ORIGIN/../lib` and, for programs, the standard loader (the install rewrites both).
- Repository checks: `check-revision.sh`, `check-dep-namespace.sh`, `check-arch.sh` pass;
  `tests/l/test_llvm_dev.py -m "static or isolation"` passes; the whole static suite has the same 20
  failures with and without this change (the baseline's, none new).

Not run: the factory path above; aarch64 and the other platforms (the package is x86_64 only);
a consumer of the 20.1.7.1 bundle (mesa) against the new `deps` floor.

## Revision log

- 2026-12-14 — 22.1.8 and 23.1.3 added as the development kit; `latest` moves to 22.1.8; the
  platform's glibc floor rises to 2.44 (measured); the hook asserts the kit's files for these
  versions and keeps asserting the translator and `libclc.pc` for 20.1.7.1.
