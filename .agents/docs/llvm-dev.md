# llvm-dev

LLVM and Clang as a **development kit**: what a program that links LLVM or Clang as a library
builds against. `status = "dev"`, no programs (it reaches its tools by payload path, because
`llvm` and `llvm-tools` own the `clang` and `llvm-config` shim names).

- Upstream: https://github.com/llvm/llvm-project (Apache-2.0 WITH LLVM-exception)
- Namespace: `xim`
- Platforms: linux x86_64 and aarch64, macOS arm64 and Windows x86_64 (static kit) for 23.1.3;
  22.1.8 and the frozen 20.1.7.1 mesa bundle remain Linux x86_64 only. Versions differ by platform on purpose
  (`platform_versions_diverge = true`, `divergence = "platform"`).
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
  makes both (`graphics/build-llvm-family.sh`); the libllvm payload is that `libLLVM.so` with
  its RUNPATH rewritten to `$ORIGIN` (the kit keeps `$ORIGIN/../lib`, which resolves to its
  `lib/` directory). Their SONAME, symbol version and dynamic symbol table match; the aarch64
  pair is byte-identical after normalizing the RUNPATH, while the earlier x86_64 kit differs
  only in debug sections.
- **Version = the upstream version** (`22.1.8`). Spec 2 creates no packaging versions (the fourth
  segment of `20.1.7.1` is not a convention to follow); a rebuild is a `revision`.
- **Locking.** Programs that link LLVM lock the exact version of `libllvm` they were built
  against (as mesa does: the ABI is exact). Floors (`>=`) are for what is genuinely backward
  compatible: glibc and gcc-runtime. The unit of ABI compatibility is major.minor.
  23.1.3 is published as `xim:libllvm@23.1.3` on Linux x86_64 and aarch64; both are built by
  `build-llvm-family.sh` from the same source and configuration as the kit. The aarch64 kit
  and library came from separate factory runs and their `libLLVM.so.23.1` is byte-identical
  after normalizing the RUNPATH; the x86_64 kit published on 2026-12-14 differs only in debug
  sections, with the same SONAME, symbol version and dynamic symbol table. 20.1.7 remains the
  mesa pin.

## The kit as the base for what comes next

The published kit is the complete `ninja install` tree and is **not pruned**: its static
archives stay because `LLVMExports.cmake` refers to every one of them. So it is also the backup
of the long part of the build, and there is no separate bundle for it. What later work needs from
LLVM it takes from the kit, not from another compile of LLVM:

- `libllvm` for a version: `cp -a lib/libLLVM.so*` out of the kit. `build-llvm-family.sh`
  makes this tarball in the same run as the kit; `xim:libllvm@23.1.3` is published for Linux
  x86_64 and aarch64.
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

## mcpp bindings

The mcpp index exposes this kit through two packages under the `llvm`
namespace, both binding `xim:llvm-dev@23.1.3` as a build-only dependency and
keeping `xim:llvm-dev` out of shipped runtime closures:

- `llvm.dev@23.1.3` — LLVM core: `include/llvm`, `include/llvm-c`,
  `libLLVM.so*`, `LLVMConfig.cmake`, `llvm-config`, `llvm-tblgen`; links
  `-lLLVM`. Its `requires = ["mcpp:c++-abi=libstdc++", "mcpp:c-abi=glibc"]`
  rejects a libc++ graph before compile because the kit is GCC/libstdc++ built.
- `llvm.libclang@23.1.3` — Clang: `include/clang`, `include/clang-c`,
  `libclang-cpp.so*`, `libclang.so*`, `ClangConfig.cmake`, `clang`/`clang++`;
  depends on `llvm.dev@23.1.3` and links `-lclang-cpp`. Clang's builtin
  resource headers (`lib/clang/23/include`) travel with it.

They share the one published xim payload; no LLVM/Clang binary is duplicated in
mcpp-index. Both require the kit's `libstdc++` ABI (GCC, or clang with
`gcc.libstdcxx`), and `llvm.libcxx` remains the separate libc++ source package.
The consumer-side contract is documented in mcpp-index's `docs/llvm-dev.md`;
the packages' `docs/skill.md` (via `mcpp info llvm.dev --agent-skill-doc` and
`mcpp info llvm.libclang --agent-skill-doc`) carry the agent-facing decision
sheet.

## Source

- Tier: the project's own source release, built by us. The source is
  `llvm-project-<v>.src.tar.xz` of `llvmorg-<v>`; its sha256 is in `tools/res/inputs.txt` and
  equals the digest GitHub records for that release asset.
- GLOBAL: `https://github.com/xlings-res/llvm-dev/releases/download/<v>/llvm-dev-<v>-linux-<arch>.tar.gz`
  (`x86_64`; `aarch64` at 23.1.3)
- macOS GLOBAL: `https://github.com/xlings-res/llvm-dev/releases/download/23.1.3/llvm-dev-23.1.3-macosx-arm64.tar.gz`
- CN: the same path on `gitcode.com/xlings-res/llvm-dev`, byte-identical (read back and compared).
- Checksums: the xpkg's digests equal the `.sha256` sidecars of both hosts.
- Auto-update: the existing `extensions.autoupdate` (sidecar-verified, GLOBAL and CN required).

## macOS kit

Built natively on a hosted `macos-15` arm64 runner by `res-build-native.yml`
(`tools/res/graphics/build-llvm-family-native.py`) with Apple Clang (`xcrun --find clang`; the
first `clang` on that runner's `PATH` is a Homebrew LLVM and must not be used), then reviewed
from the run's draft release before publication (design `2026-12-18-llvm-infrastructure-windows-macos-supplement-design.md`, §8).
Same shape as Linux: shared `libLLVM` and `libclang-cpp`, `libclang`, RTTI on, plugins on,
targets `X86;AMDGPU;SPIRV`. Deployment target 14.0 (`minos 14.0`).

| asset | size | sha256 |
|---|---|---|
| `llvm-dev-23.1.3-macosx-arm64.tar.gz` | 167 MiB | `452ba92aaea4fedd42199de9a67395233bcbf04118b8336b999ee88da10e1017` |

Mach-O facts measured on the archive: arm64 only; install names `@rpath/<name>`; the tools
carry `@loader_path/../lib`; every other dependency is `/usr/lib` or `/System`. There is no
`deps`: nothing of the host's beyond the system libraries is loaded, and no `selfcontain.seal`
(an ELF-only step). The hook looks up `libLLVM.dylib` and `libclang-cpp.dylib` where Linux looks up
the `.so` names.

## Windows kit

Built natively on a hosted `windows-2022` runner by the same script (clang-cl, `/MD`), reviewed
from the run's draft release, then published. **Static shape**: `LLVM*.lib` and `clang*.lib`
component libraries, `LLVM-C.dll` + `LLVM-C.lib` and `libclang.dll` + `libclang.lib` (the C APIs),
RTTI on, plugins off (`LLVM_ENABLE_PLUGINS=ON` makes LLVM's export annotations `dllimport`, which a
static build cannot compile), targets `X86;AMDGPU;SPIRV`. There is no shared C++ DLL kit: that shape
does not compile on 23.1.3 (a `dllexport` member of a `dllexport` class in `VPlan.h`), so there is no
Windows `libllvm` either.

| asset | size | sha256 |
|---|---|---|
| `llvm-dev-23.1.3-windows-x86_64-static.zip` | 369 MiB (1.3 GiB installed) | `d5d3b8fe2b1856d8bfae30974db4331153004f8fbf68f5f66340692449650271` |

The kit installs a *distribution*, not every tool (`LLVM_DISTRIBUTION_COMPONENTS`; a full install of
this build is 3.4 GiB, 2.5 GiB of it 109 statically linked executables): `clang` (with `clang++`,
`clang-cl`, `clang-cpp`), `llvm-config`, `llvm-tblgen`, the headers, the libraries and the CMake
packages. The installed `LLVMExports.cmake` lists exactly `llvm-tblgen` and `llvm-config`, and
`ClangTargets.cmake` exactly `clang`, so `find_package(LLVM)` / `find_package(Clang)` stay
consistent. The tools of `xim:llvm-tools` are not duplicated.

Runtime: the binaries import the Visual C++ runtime (`VCRUNTIME140.dll`, `MSVCP140.dll`, ...),
everything else is `kernel32`/UCRT/system. The recipe declares `deps.runtime = { "xim:vcruntime" }`
and the install hook copies its DLLs into `bin/` (app-local, the loader's first search directory);
the archive carries none. The hook's contract list is the static kit's (`bin/llvm-config.exe`,
`bin/LLVM-C.dll`, `lib/LLVM-C.lib`, `bin/libclang.dll`, `lib/LLVMCore.lib`, the CMake packages
and headers).

## Linking

Dynamic glibc (Linux). Measured on the payload (`readelf -V`, every ELF file):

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

Linux x86_64 and aarch64, 2026-12-16. The 23.1.3 aarch64 kit was built in the `res-build`
factory (run 49631198373, `only=llvm-dev@23.1.3`, arm runner, 1h23m; the matrix also built
the duplicate x86_64 kit in 1h26m and its artifact was not published, the published x86_64
asset stays the one from 2026-12-14). The `check_factory_paths` scan was tightened in the
same branch to match `scratchpad` only as a path component (LLVM 23's `OMPIRBuilder.h` prose
uses the word); with that fix the factory builds pass.

| asset | sha256 |
|---|---|
| `llvm-dev-22.1.8-linux-x86_64.tar.gz` (231 MB) | `bacd996f8dc4fe60cb0d17d3c719b19c4dfaa847605715fbe35b6889eccb47af` |
| `llvm-dev-23.1.3-linux-x86_64.tar.gz` (236 MB) | `a164433e3cfef68a2c925f4d1b414803ee94a043da23bcfbf37fb96c7ed9b24f` |
| `llvm-dev-23.1.3-linux-aarch64.tar.gz` (234 MB) | `df4805221b1000dfbc54bcb572948d92bb8fd6a26cb3fd4ce8cbf5ca145a43dc` |

Published to `github.com/xlings-res/llvm-dev` and `gitcode.com/xlings-res/llvm-dev` (tags
`22.1.8`, `23.1.3`, each with a `.sha256` sidecar) with gitany; every 23.1.3 asset was
downloaded again from both hosts and compared byte for byte with the factory artifact
(identical). In fresh isolated homes, from the published x86_64 assets:

- `xlings install llvm-dev` resolves `latest` to 23.1.3 and installs glibc 2.44.3,
  gcc-runtime and the kit; 22.1.8 stays installable; the CN mirror setting installs from
  GitCode with the same digest. Remove leaves nothing, a second remove is a clean no-op, a
  second install says "already installed". 20.1.7.1 still installs with the hook and its
  `libclc.pc` is relocated.
- With no environment: `llvm-config --version`, `--targets-built` (`X86 AMDGPU SPIRV`),
  `--has-rtti` (`YES`), `--shared-mode` (`shared`), `clang --version` report the version.
- A CMake program doing `find_package(LLVM CONFIG)` and `find_package(Clang CONFIG)` and
  linking `LLVM` and `clang-cpp` configures, links and runs against each x86_64 kit.
- Archive scans: top directory `llvm-dev-23.1.3`, no build-directory, home, user or host path in
  any file, and `README.provenance` clean of local paths, usernames and hostnames. For the
  aarch64 archive: 96 surface ELF files all aarch64; `lib/libLLVM.so.23.1` compares
  byte-identical with the published `libllvm@23.1.3` library
  from the separate factory run after normalizing the kit's `$ORIGIN/../lib` RUNPATH to
  `$ORIGIN` (same size, same SONAME `libLLVM.so.23.1`, symbol version `LLVM_23.1`).
- Repository checks: `check-revision.sh`, `check-dep-namespace.sh`, `check-arch.sh` pass;
  `tests/l/test_llvm_dev.py -m "static or isolation"` passes.

macOS arm64, 2026-12-18: the kit was built and the draft archive reviewed (digest equals its
sidecar, Mach-O/rpath facts above, `README.provenance` and CMake files free of builder paths);
published to `xlings-res/llvm-dev` on both hosts and read back byte-identical. Install and
verify tests for the recipe run in the `install (macosx)` CI job of the pull request.

Windows x86_64, 2026-12-18: the first full build produced a 3.4 GiB tree; the build with the
distribution above produced 1316 MiB in 3888 files (6 executables, 4 DLLs, 177 static libraries =
518 MiB). Reviewed from the draft archive: digest equals its sidecar and the digest GitHub records;
top directory `llvm-dev-23.1.3`; every contract file present; no builder path in any file under
40 MiB; `README.provenance` clean. Published to `xlings-res/llvm-dev` on both hosts and read back
byte-identical. The runner's own probe (compile, link and run a program against the kit with
llvm-config's flags, with the packaged clang) and the PE-import scan ran in the build job. The recipe's
install and verify tests run in the `install (windows)` CI job.

Not run: executing the aarch64 kit on an aarch64 host (its build-time checks ran inside the
factory's aarch64 SubOS; local checks were ELF/metadata and byte comparison); the macOS kit on
a machine of ours (only the hosted runner); a Windows machine without the Visual C++ runtime installed machine-wide; a consumer of the 20.1.7.1 bundle (mesa)
against the 2.44 floor.

## Revision log

- 2026-12-14 — 22.1.8 and 23.1.3 added as the development kit; `latest` moves to 22.1.8; the
  platform's glibc floor rises to 2.44 (measured); the hook asserts the kit's files for these
  versions and keeps asserting the translator and `libclc.pc` for 20.1.7.1.
- 2026-12-16 — `latest` moves to 23.1.3; 23.1.3 gains the Linux aarch64 artifact from the
  `build-llvm-family.sh` factory run (existing x86_64 URL and digest unchanged); `archs` names
  both architectures; `xim:libllvm@23.1.3` is published for both Linux architectures from the
  family build. The aarch64 build uses gcc 16.2.0 (the index's oldest aarch64 gcc; no 15.x
  exists there); x86_64 builds with gcc 15.1.0. macOS and Windows kits remain a future gap.
- 2026-12-18 — 23.1.3 gains the macOS arm64 kit (`xpm.macosx`, new `archs` entry `arm64`, the
  hook picks library names by platform and seals only on Linux). The Windows kit is not
  published yet.
- 2026-12-18 (later) — 23.1.3 gains the Windows x86_64 static kit (`xpm.windows`, `deps.runtime =
  xim:vcruntime`, the DLLs placed app-local by the hook, a Windows contract list, `.zip` root found by
  `libclang.lib`).
