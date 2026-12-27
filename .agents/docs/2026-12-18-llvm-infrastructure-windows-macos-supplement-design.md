# LLVM infrastructure development: Windows and macOS supplement (design)

Date: 2026-12-18
Status: revised design (revision 5) — direction confirmed; implementation in
progress. Revision 5 removes contradictions with the confirmed "mcpp: issue
only / libcxx feature-gated" decision, aligns the text with the implemented
script/workflow, and records five further decisions (D9–D13) in **§8
(authoritative where it differs from earlier sections)**.
Scope:

- Confirmed direction: (1) the recommended per-platform kit shape (macOS
  shared dylib + RTTI; Windows: clang-cl shared DLL superset and the static
  industry-standard shape built as two independent legs, probe-gated, D9); (2) final
  GitHub/GitCode assets are supplemented locally with `gitany`; all changes
  enter each repository through PRs whose required CI is green, following
  `xim-pkgindex` and `mcpp-index` conventions; (3) libc++ Windows support is
  **feature-gated** (`mcpplibs/libcxx` `windows-msvc-abi`, default off) so the
  published `23.1.3.1` package works once the upstream `mcpp` fix lands, while
  this round files a `mcpp` issue only and does not modify `mcpp`.
- Packaging and design hygiene: packaged assets must contain **no build-machine
  paths and no undeclared host/builder dependencies**; this design document,
  PR descriptions and logs must contain **no private information**.

- Supplement to `.agents/docs/2026-12-16-llvm-infrastructure-dev-support-design.md`
  (the Linux-only `llvm.dev` / `llvm.libclang` binding design).
- **Completeness target: LLVM 23.1.3, all infrastructure, all platforms.**
  Every LLVM infrastructure package/asset in the 23.1.3 line must exist and
  work on Linux (x86_64/aarch64), macOS arm64 and Windows x86_64. Older lines
  (20.1.7.1, 22.1.8) keep their existing platform coverage; 23.1.6/23.1.8 are
  not added.
- `openxlings/xim-pkgindex`: `xim:llvm-dev@23.1.3` and `xim:libllvm@23.1.3`
  payloads for macOS arm64 and Windows x86_64, a **reusable native-host
  packaging CI**, a dedicated **draft release** for artifact review/storage,
  recipes/tests/docs. `xim:llvm`, `xim:llvm-tools`, `xim:libcxx-headers` already
  cover 23.1.3 on all three platforms and are unchanged.
- `mcpplibs/mcpp-index`: `llvm.dev@23.1.3`, `llvm.libclang@23.1.3` (and
  `llvm.libcxx` 23.1.3 packaging revision) on macOS and Windows; descriptors,
  install hooks, generated manifests, skills, examples, docs, and verification
  of the existing 23.1.3 source packages (`llvm.compiler-rt-builtins`).
- `mcpplibs/libcxx`: a feature-gated Windows-capable packaging revision
  (`23.1.3.1`, `windows-msvc-abi` default off; no Windows claim until the
  engine fix is available). The feature name carries the ABI (`msvc-abi`)
  because `windows-gnu` uses Itanium ABI (already via `mingw-w64-sysroot`);
  the default only switches to the MSVC ABI after upstream `mcpp` support
  lands, as documented in `mcpp.toml`.
- `mcpp` core: **issue only in this round** — the known engine prerequisite
  (`graph_runtime_compile_flags` forcing MinGW PE flags on `windows-msvc`) is
  reported upstream with reproduction and expected behaviour; no `mcpp` code
  change and no index workaround is made now. The feature-gated Windows path
  is prepared so that the upstream fix unlocks it without another libcxx tag.
  `mcpp-plugins`: no change planned.

Related records:

- `.agents/docs/2026-12-16-llvm-infrastructure-dev-support-design.md`
- `.agents/docs/2026-12-16-llvm-2313-support-completeness-design.md`
- `.agents/docs/llvm-dev.md` (the xim kit contract and LLVM line)
- `mcpplibs/mcpp-index` `.agents/docs/2026-12-16-add-llvm-dev-support-packages.md`
- `mcpplibs/mcpp-index` `.agents/docs/2026-12-16-add-llvm-2313-source-packages.md`
- `mcpplibs/libcxx` `README.md` (Windows probe note)

---

## 0. Core points

1. **Completeness is defined on the 23.1.3 line.** The supplement finishes
   23.1.3's platform coverage for every LLVM infrastructure artifact:
   `xim:llvm-dev@23.1.3` and `xim:libllvm@23.1.3` gain macOS arm64 and Windows
   x86_64 assets; `llvm.dev@23.1.3` and `llvm.libclang@23.1.3` gain `macosx`
   and `windows`; `llvm.libcxx` gets a `23.1.3.1` packaging revision that
   carries the feature-gated (`windows-msvc-abi`, default off) Windows MSVC ABI
   path, claimed only after the upstream `mcpp` fix; `llvm.compiler-rt-builtins@23.1.3`, `xim:libcxx-headers@23.1.3`,
   `xim:llvm@23.1.3` and `xim:llvm-tools@23.1.3` are verified/kept complete
   (already all-platform where applicable). No 20/22 backfill and no 23.1.6/23.1.8
   platform work.

2. **Industry practice (surveyed 2026-12-18) supports a per-platform shape.**
   - **Linux/macOS** dev toolchains conventionally install one shared
     `libLLVM` (+ `libclang-cpp` where packaged) with **RTTI on**: Fedora
     (`LLVM_BUILD_LLVM_DYLIB=ON`, `LLVM_LINK_LLVM_DYLIB=ON`,
     `CLANG_LINK_CLANG_DYLIB=ON`, `LLVM_ENABLE_RTTI=ON`), Arch
     (`LLVM_BUILD_LLVM_DYLIB=ON`, `LLVM_ENABLE_RTTI=ON`), Homebrew macOS
     (`LLVM_LINK_LLVM_DYLIB=ON`, `LLVM_ENABLE_RTTI=ON`, Darwin
     `LLVM_BUILD_LLVM_C_DYLIB=ON`).
   - **Windows MSVC ABI** conventionally ships **static component libraries
     plus C API DLLs** (`LLVM-C.dll`, `libclang.dll`): the official LLVM 23.1.3
     Windows archive (static `LLVM*.lib`, RTTI off, plugins off, targets
     without AMDGPU/SPIRV), vcpkg's LLVM port (static on Windows; RTTI an
     opt-in feature; `LLVM_BUILD_LLVM_DYLIB` only as a Linux-arm64 workaround),
     and LLVM's own CMake documentation (`LLVM_BUILD_LLVM_DYLIB` /
     `LLVM_LINK_LLVM_DYLIB`: "not available on Windows"; `BUILD_SHARED_LIBS` on
     Windows only with MinGW, not the Microsoft toolchain).
   - A shared `libLLVM.dll` does exist in the wild on Windows GNU:
     MSYS2 MinGW builds `LLVM_BUILD_LLVM_DYLIB=ON`, `LLVM_LINK_LLVM_DYLIB=ON`,
     `LLVM_ENABLE_RTTI=ON`; LLVM 23 CMake also contains an explicit
     `LLVM_BUILD_LLVM_DYLIB_VIS` option (test-oriented) that lets `clang-cl`
     build a shared `LLVM` DLL, while the documentation still calls the option
     unavailable on Windows.
   - **libc++ on Windows**: MSVC STL is the MSVC-ABI default; libc++ is used
     on Windows through `clang-cl` (MSVC ABI) or llvm-mingw/MinGW
     (`windows-gnu`, UCRT + libc++ + libunwind + compiler-rt — already what
     `xim:mingw-w64-sysroot` carries). Official Windows LLVM releases ship no
     libc++.

3. **Resulting kit decision.** macOS follows the Unix habit directly: source
   build of `llvm-project-23.1.3` with shared `libLLVM.23.1.dylib` +
   `libclang-cpp.23.1.dylib` + `libclang.dylib`, RTTI on, plugins on, targets
   `X86;AMDGPU;SPIRV`, system libc++/libSystem, deployment target 14.0.
   Windows starts from the **industry-standard static kit built from source**
   (to fix the contract upstream's archive lacks: RTTI on, targets
   `X86;AMDGPU;SPIRV`, plugins on, `LLVM-C.dll`/`libclang.dll`), and **also
   attempts the clang-cl shared DLL (`LLVM.dll` + `clang-cpp.dll`)** (best-effort
   parity with the Linux/macOS bindings; spike-gated). The two shapes are
   different CMake configurations, not one build with two outputs (§8.1).
   `llvm.dev` / `llvm.libclang` on Windows consume the shared DLL when present
   and the static shape as the guaranteed fallback (link interface generated
   from the kit's `llvm-config`/CMake data; CMake lane always). The exact
   Windows shape is recorded by the packaging CI's probe. **Decision
   confirmed: this recommended shape is adopted.**

4. **Reusable packaging CI, not a throw-away draft-PR harness.** A permanent
   reusable workflow in `openxlings/xim-pkgindex` (`workflow_call` +
   `workflow_dispatch`, e.g. `.github/workflows/res-build-native.yml`) runs a
   native-host packaging script on `macos-15` (arm64) and `windows-2022`
   (x86_64), performs contract probes on the runner, scrubs build paths, and
   uploads the resulting assets + `.sha256` sidecars to a **dedicated GitHub
   draft release** (review tag, distinct from the final `23.1.3` tag) for
   storage and review without exposing them to users or changing the release
   `latest`. Other native-host resources can call the same workflow with
   `what`/`version`/script inputs.

5. **Publishing is a separate, reviewed step.** After review from the draft
   release, assets are added (never replaced) to the final
   `github.com/xlings-res/<package>` release tag `23.1.3`; the same bytes plus
   `.sha256` sidecars are then supplemented to GitCode **from a local machine
   with `gitany` only**, into the organisation `tools/mirror_orgs.py` resolves:
   the existing project keeps its org (`xlings-res` for `llvm-dev`/`libllvm`),
   new projects go to `xlings-res-1`…`-4` (the shard naming the design uses,
   e.g. `xlings-res` or `xlings-res-1`). Both hosts are read back and compared
   by content. No automatic GitHub-to-GitCode publish job and no `publish.py`
   extension are part of this supplement. Draft releases are deleted after the
   final publication is recorded (or kept only as long as review needs them).

6. **MCpp bindings become cross-platform without POSIX shell in hooks.**
   `llvm.dev` / `llvm.libclang` add `macosx = { ref = "linux" }` and
   `windows = { ref = "linux" }`. Install hooks are rewritten with
   `xim.libxpkg.fs`/`path` (no `ln`, `find`, `io.popen`), assert the platform's
   contract files, and create a farm that works on Windows without Developer
   Mode/admin (junction/hardlink with `fs.copy` fallback; measured header sizes
   ~40 MB LLVM + ~35 MB Clang). Generated manifests carry per-platform
   `requires`, link interface and runtime directories; Windows uses mcpp's
   `runtime_search_dirs`/`place-dlls` (PE has no rpath). Example members are
   widened from `cfg(os = "linux")` to macOS/Windows with small portability
   shims.

7. **libc++ on Windows is added for the MSVC-ABI row as a new packaging
   revision `23.1.3.1`, behind the `windows-msvc-abi` feature (default off).**
   `mcpplibs/libcxx` tag `23.1.3.1` carries the `src/support/win32` units,
   Windows `__config_site`/win32 thread API, the MSVC-ABI exception/runtime
   selection (probed, not guessed), and a Windows-gated example, all under the
   feature; `platforms` does **not** gain `"windows"` until the upstream
   `mcpp` fix is released and the feature is verified (D5). The existing
   `23.1.3` tag and descriptor entry stay immutable. Windows GNU already has llvm-mingw
   libc++ through `xim:mingw-w64-sysroot`; that row is not duplicated here.

8. **One concrete `mcpp` engine prerequisite is already known.** The
   `llvm.libcxx` README records a Windows probe stopping at `invalid exception
   model 'dwarf' for target 'x86_64-pc-windows-msvc'`; current `mcpp` still
   emits `-fdwarf-exceptions` for every PE target when the graph supplies the
   C++ runtime (`graph_runtime_compile_flags`), and also emits
   `-femulated-tls` on PE. On the MSVC-ABI row the runtime is SEH/vcruntime
   with native TLS; the engine must confine those flags to the non-MSVC
   (MinGW/openkal) PE rows. In this round it is **reported only**
   (`mcpp-community/mcpp` issue #1100); the fix is an upstream release that
   unlocks the already-published feature-gated `23.1.3.1`; no index workaround
   and no `mcpp` change from this work.

9. **Completeness is verified on native platforms through CI.** The reusable
   packaging workflow runs build + contract probes on macOS/Windows runners and
   stores results in the draft release; mcpp-index CI's existing `macos-15` /
   `windows-2022` workspace legs build and run the widened LLVM example
   members once the packages/assets are published; xim-pkgindex CI installs
   and verifies the updated recipes on macOS/Windows runners. Linux aarch64 is
   covered by the existing xim kit tests; Windows arm64 and macOS x86_64 are
   out of scope and recorded as such.

10. **Assets are clean of build-machine paths and dependencies.** No payload
    file (binary, static library, CMake config, `llvm-config`, provenance,
    sidecar) may contain a build-machine/source/user/host path, and no payload
    or hook may depend on a build-machine toolchain, an undeclared host
    library/tool, or an unshipped runtime. Every runtime dependency is either
    an allowed platform system component, shipped in the payload, or declared
    through `xim:` deps / mcpp `requires`; Windows CRT/VC runtime closure is
    explicit; hooks use only the package system's APIs and declared xim
    packages. A failing scan blocks the build and publication.

11. **Every change merges through its repository's PR/CI rules.** Work is split
    into one-concern PRs: the reusable workflow + packaging script (maintainer
    scope for `.github/**` and `tools/**`), `xim-pkgindex` recipe PRs,
    `mcpplibs/libcxx` `23.1.3.1` PR, and `mcpp-index` descriptor/example PRs;
    the `mcpp` engine fix is an upstream dependency tracked by issue #1100, not
    a PR of this work. Each PR follows the repository's
    template, authorship line, local verification and required CI checks;
    nothing merges red, no direct pushes to `main`, and no private information
    (local paths, usernames, hostnames, e-mail addresses, tokens) appears in
    the design document, PR text, logs or assets.

---

## 1. Verified facts at the base (2026-12-18)

### 1.1 Current inventory and 23.1.3 completeness gaps

| Package / asset | 23.1.3 Linux | 23.1.3 macOS | 23.1.3 Windows | Action in this supplement |
|---|---|---|---|---|
| `xim:llvm@23.1.3` | x86_64, aarch64 | arm64 | x86_64 | already complete; unchanged |
| `xim:llvm-tools@23.1.3` | x86_64, aarch64 | arm64 | x86_64 | already complete; unchanged |
| `xim:llvm-dev@23.1.3` | x86_64, aarch64 | **missing** | **missing** | add macOS arm64 + Windows x86_64 assets/entries |
| `xim:libllvm@23.1.3` | x86_64, aarch64 | **missing** | **missing** | add macOS arm64 runtime asset/entry; Windows x86_64 **N/A** (no shared libLLVM on 23.1.3, §8.10) |
| `xim:libcxx-headers@23.1.3` | all platforms (one text archive) | yes | yes | already complete; unchanged |
| `llvm.dev@23.1.3` | linux only | **missing** | **missing** | add `macosx`/`windows`, cross-platform hook/manifest/skill |
| `llvm.libclang@23.1.3` | linux only | **missing** | **missing** | add `macosx`/`windows`, cross-platform hook/manifest/skill |
| `llvm.libcxx` on 23.1.3 line | 23.1.3 (linux/macos/ios) | yes | **not claimed** | add packaging revision `23.1.3.1` with the feature-gated Windows MSVC ABI path (`windows-msvc-abi`, default off; claim after mcpp #1100 fix); keep `23.1.3` immutable |
| `llvm.compiler-rt-builtins@23.1.3` | source package | `ref = "linux"` | `ref = "linux"` | verify Windows/host completeness in workspace/tests; fix only what is genuinely missing |
| `std-freestanding@0.5.2` | Windows dep on `xim:libcxx-headers@23.1.3` | n/a | pin already 23.1.3 | unchanged |

Current blockers in the Linux-only pieces:

- `llvm-dev.lua` has only `xpm.linux`, checks Linux `.so` names and calls
  ELF-only `selfcontain.seal`; `libllvm.lua` has only `xpm.linux`, hardcodes
  `libLLVM.so.*`.
- `llvm.dev.lua` / `llvm.libclang.lua` have only `xpm.linux`, generated
  manifests fixed to `libstdc++`/`glibc`, hooks using `ln -sfn` +
  `io.popen("find ...")`; examples are `cfg(os = "linux")` and use
  `dladdr`/`/proc/self/exe`/`.so`.
- `mcpplibs/libcxx` `platforms = ["linux", "macos", "ios"]`; its README records
  the Windows probe failure and the engine gap (1.4).
- `llvm.libcxx.lua` descriptor already has `windows = { ref = "linux" }` for
  source URLs, so a new version entry inherits Windows without changing the
  descriptor's platform blocks.

### 1.2 Upstream 23.1.3 release archives (measured 2026-12-18)

| Property | `LLVM-23.1.3-macOS-ARM64.tar.zst` | `clang+llvm-23.1.3-x86_64-pc-windows-msvc.tar.zst` |
|---|---|---|
| size / entries | 871 MB compressed, 10,782 entries (~8.2 GB unpacked) | 276 MB compressed, 4,986 entries (~4.3 GB unpacked) |
| headers | `include/llvm` (~37 MB), `include/llvm-c`, `include/clang` (~33 MB), `include/clang-c`, `include/c++/v1` | `include/llvm` (~40 MB), `include/llvm-c`, `include/clang` (~35 MB), `include/clang-c` (~75 MB total) |
| CMake packages | `lib/cmake/llvm`, `lib/cmake/clang` | same |
| tools | `bin/llvm-config`, `llvm-tblgen`, `clang`, `clang++` + many optional tools | same with `.exe` |
| shared C++ libs | **no `libLLVM*.dylib`**; 213 static `libLLVM*.a`; `libclang-cpp.23.1.dylib` + symlink, `libclang.dylib`, `libc++.1.0.dylib`, `libc++abi`, `libunwind`, LTO/Remarks/MLIR/lldb dylibs | **no `libLLVM.dll` / `libclang-cpp.dll`**; 147 static `LLVM*.lib` + clang static `.lib`s; `LLVM-C.dll`/`LLVM-C.lib`, `libclang.dll`/`libclang.lib` |
| recorded build contract | upstream `Release.cmake` leaves LLVM's default `LLVM_ENABLE_RTTI=OFF`; static LLVM libs (macOS `libclang-cpp.dylib` statically embeds LLVM) | `LLVMConfig.cmake`: `LLVM_ENABLE_RTTI OFF`, `LLVM_ENABLE_PLUGINS OFF`, `LLVM_ENABLE_SHARED_LIBS OFF`, targets `AArch64;ARM;X86;BPF;WebAssembly;RISCV;NVPTX` (no AMDGPU/SPIRV), `LLVM_ENABLE_EH OFF` |
| runtime imports | macOS binaries use system dylibs | upstream `.exe`/DLLs import only system DLLs (static CRT) |

Neither archive satisfies the `llvm-dev@23.1.3` contract (RTTI on,
`X86;AMDGPU;SPIRV`, plugins, shared pair). Building from the same source digest
as Linux (`tools/res/inputs.txt`: `llvm-project 23.1.3 c44186...`) is required.

### 1.3 Industry practice survey (2026-12-18)

| Ecosystem | Platform | LLVM libraries | RTTI | Notes |
|---|---|---|---|---|
| LLVM 23.1.3 official source/CMake docs | all | `LLVM_BUILD_LLVM_DYLIB` / `LLVM_LINK_LLVM_DYLIB` documented as "not available on Windows"; `BUILD_SHARED_LIBS` on Windows only MinGW, not Microsoft toolchain | default OFF (release archives) | CMake source additionally has `LLVM_BUILD_LLVM_DYLIB_VIS` (explicit test option) allowing clang-cl to build a DLL |
| LLVM 23.1.3 upstream release archives | macOS/Windows | macOS: static `libLLVM*.a` + `libclang-cpp.23.1.dylib` (statically embeds LLVM); Windows: static `LLVM*.lib` + `LLVM-C.dll` + `libclang.dll` | OFF | plugins OFF on Windows; Windows targets exclude AMDGPU/SPIRV |
| Fedora `llvm.spec` | Linux | `LLVM_BUILD_LLVM_DYLIB=ON`, `LLVM_LINK_LLVM_DYLIB=ON`, `CLANG_LINK_CLANG_DYLIB=ON` | ON | one shared LLVM + shared clang-cpp |
| Arch `llvm` PKGBUILD | Linux | `LLVM_BUILD_LLVM_DYLIB=ON` | ON | shared distro package |
| Homebrew `llvm` formula | macOS | `LLVM_LINK_LLVM_DYLIB=ON` (builds dylib); `LLVM_BUILD_LLVM_C_DYLIB=ON` on Darwin | ON | shared dylib + C dylib |
| MSYS2 `mingw-w64-llvm` PKGBUILD | Windows GNU | `LLVM_BUILD_LLVM_DYLIB=ON`, `LLVM_LINK_LLVM_DYLIB=ON` | ON | shared DLL on the GNU ABI; targets all |
| vcpkg `llvm` port | Windows MSVC | static component libs; `LLVM_BUILD_LLVM_DYLIB` only as a Linux-arm64 workaround | opt-in feature `enable-rtti` | standard Windows-MSVC static dev package |
| libc++ on Windows | Windows | official LLVM releases ship no libc++; MSVC STL is the MSVC-ABI default; libc++ is available via clang-cl (MSVC ABI) or llvm-mingw/MinGW | — | `xim:mingw-w64-sysroot` already carries llvm-mingw libc++ for `windows-gnu` |

Interpretation: the supplement's macOS shared-dylib + RTTI-on kit follows the
Unix distro/Homebrew habit. On Windows, the industry-standard dev package for
the MSVC ABI is static libraries + C API DLLs; a unified shared C++ DLL is a
GNU-Abi (MSYS2) or experimental clang-cl path, not the documented standard.
The design therefore makes the static kit the Windows baseline (built from
source to obtain RTTI/targets/plugins that the upstream archive lacks) and
keeps the clang-cl shared DLL as an attempted superset (Decision D1; a
separate CMake configuration, see §8.1).

### 1.4 Toolchain, ABI and engine facts in mcpp (read from `mcpp` source/docs)

- macOS default toolchain is `llvm@23.1.3`; target `arm64-apple-macos14.0`;
  target side reports `c-abi libSystem`, `c++-abi libc++`.
- Windows with a usable MSVC installation defaults to `llvm@23.1.3` targeting
  `x86_64-windows-msvc`: `c-abi ucrt`, `c++-abi msvc-stl`. Without usable
  MSVC, the default is `gcc@16.2.0` targeting `x86_64-windows-gnu`; with the
  `xim:mingw-w64-sysroot` base, `llvm@23.1.3` serves `*-windows-gnu` with
  UCRT + libc++ + libunwind + compiler-rt.
- Manifest layer spellings: `mcpp:c-abi=glibc|ucrt|libSystem`,
  `mcpp:c++-abi=libstdc++|libc++|msvc-stl`, `mcpp:compiler=llvm`.
- `requires` is checked after toolchain resolution; a package built against
  one C++ ABI refuses another before compilation.
- `[runtime] runtime_search_dirs`: ELF/Mach-O rpath only; Windows: no linker
  flag, after link mcpp places imported DLLs from these directories beside the
  program (`place-dlls`, mcpp >= 2026.9.26.2). `link_library_dirs` maps to
  `-L`/`/LIBPATH:`.
- On the MSVC ABI, `msvc_wants_static_crt` is true only for
  `linkage = "static"` or `cxx_runtime = "self-contained"`; the default is
  dynamic CRT (`/MD`) with the toolchain-coupled redistributable.
- Graph-supplied C++ runtime (`provides = ["hosted-standard-library",
  "mcpp:c++-abi=..."]`): the engine broadcasts headers, adopts the package's
  std module and links with `-nostdlib++`; `distribution.cppm` returns
  `SelfContained` with `-nostdlib++` for `graphCxxRuntime` before the PE
  branch.
- **Known engine gap**: `modules/toolchain-model/src/model.cppm`
  `graph_runtime_compile_flags(tc)` runs when `tc.targetCxxRuntime` (graph
  C++ runtime) and unconditionally appends `-fdwarf-exceptions` and
  `-femulated-tls` for any PE target (`t->is_pe()`). On
  `x86_64-pc-windows-msvc` clang rejects `-fdwarf-exceptions` (`invalid
  exception model 'dwarf'`; MSVC ABI uses SEH/vcruntime), and native TLS
  through `_tls_index` is the hosted CRT model. `llvm.libcxx`'s README records
  this exact failure from a 2026-09-14.1 probe; the code is still present in
  the current `mcpp` tree. Restricting those flags to non-MSVC PE rows
  (MinGW/openkal-style PE with graph libunwind) is an owning-repo fix.

### 1.5 libc++ Windows facts (from the `mcpplibs/libcxx` 23.1.3 tree)

- `mcpp.toml` comment: Windows needs `_LIBCPP_HAS_THREAD_API_WIN32`, the
  `src/support/win32` units, and `_LIBCPP_NO_VCRUNTIME`; the package does not
  carry them.
- Source paths already present:
  - `src/support/win32/{compiler_rt_shims,locale_win32,support,thread_win32}.cpp`;
  - `_LIBCPP_WIN32API` branches in filesystem, random, threads, locale,
    iostream/system_error/chrono/atomic, etc.;
  - `__config_site` currently has all four thread-API macros 0, and `__config`
    auto-selects `_LIBCPP_HAS_THREAD_API_WIN32` on `_LIBCPP_WIN32API`; a
    Windows build can set it explicitly;
  - `_LIBCPP_ABI_MICROSOFT` is auto-defined when `_WIN32 && _MSC_VER`;
    `_LIBCPP_ABI_VCRUNTIME` is defined unless `_LIBCPP_NO_VCRUNTIME` is set.
    With vcruntime, libc++ uses `<vcruntime_exception.h>` /
    `<vcruntime_typeinfo.h>` and vcruntime's `std::exception`/`std::bad_alloc`;
    without it, libc++ defines them. MinGW targets (`_WIN32` without
    `_MSC_VER`) take the Itanium ABI path.
  - `random_device` on Win32 uses `rand_s`; filesystem uses Win32 APIs;
    `support/win32/thread_win32.cpp` uses `windows.h`.
  - Upstream `libcxxabi` CMake has clang-cl configurations
    (`llvm-libc++abi-{static,shared}-clangcl.cfg.in`), but also documents that
    libc++abi provides the Itanium ABI while MSVC targets use the MS C++ ABI;
    the exact libc++abi unit subset for the MSVC-ABI row must be measured.
- `xim:mingw-w64-sysroot` already ships llvm-mingw's libc++ (`libc++.a`,
  headers, `share/libc++/v1/std.cppm`) for `windows-gnu`.

### 1.6 Repository CI and publishing facts

- `xim-pkgindex/.github/workflows/res-build.yml` builds Linux resources on
  `ubuntu-24.04` / `ubuntu-24.04-arm` in containers; `publish.py` publishes
  GLOBAL from a main run and CN from a CN machine with `--region cn`; assets
  are added, never replaced (`kept-published`).
- `tools/mirror_orgs.py` resolves the GitCode org for a per-package mirror:
  existing projects keep their org (`xlings-res` for `llvm-dev`/`libllvm`);
  new packages go to the shard orgs `xlings-res-1`…`-4` (`.github/mirror-orgs.json`
  pins exceptions); `tools/xpkg_ci.py` exposes `resolve_gitcode_repo` and
  `ensure_mirror_repos`.
- `gitany` supports release lifecycle directly: `release create --draft
  <true|false>`, `release edit --draft`, `asset upload` (ensured by digest,
  `--replace` explicit), `asset list/download/verify/delete`, and
  `release get --latest` ignores drafts/prereleases. `tools/gitany_client.py`
  wraps these calls with timeouts/redaction.
- `mcpp-index/.github/workflows/validate.yml` runs workspace legs on
  `ubuntu-latest` (GCC default + `llvm` toolchain), `macos-15` (macosx-arm64)
  and `windows-2022` (windows-x86_64). The LLVM example members are currently
  Linux-gated, so widening their `cfg` makes those legs real acceptance runs.
- A `pull_request` workflow in a draft PR runs with a read-only token and no
  secrets and cannot use `workflow_dispatch`; `workflow_dispatch` /
  `workflow_call` on `main` are the right triggers for a reusable native
  packaging workflow with write access. Precedent for using CI as the
  macOS/Windows build host: `mcpp-index` `.agents/docs/2026-07-19-full-platform-support-plan.md`
  §7.

---

## 2. Decisions

### D1 — Kit shape per platform, informed by industry practice

**macOS arm64 (shared, Unix habit).** Source build of
`llvm-project-23.1.3.src.tar.xz` with the family contract:

```text
LLVM_ENABLE_PROJECTS=clang
LLVM_TARGETS_TO_BUILD="X86;AMDGPU;SPIRV"
LLVM_BUILD_LLVM_DYLIB=ON
LLVM_LINK_LLVM_DYLIB=ON
CLANG_LINK_CLANG_DYLIB=ON
LLVM_ENABLE_RTTI=ON
LLVM_ENABLE_EH=OFF
LLVM_ENABLE_PLUGINS=ON
LLVM_INCLUDE_TESTS/EXAMPLES/BENCHMARKS/DOCS=OFF
CLANG_INCLUDE_TESTS=OFF
LLVM_ENABLE_TERMINFO/LIBEDIT/LIBXML2/ZLIB/ZSTD/LIBPFM/CURL/HTTPLIB/Z3_SOLVER=OFF
CMAKE_OSX_DEPLOYMENT_TARGET=14.0
CMAKE_INSTALL_RPATH=@loader_path/../lib
CMAKE_BUILD_WITH_INSTALL_RPATH=ON
# keep LLVM_VERSIONED_DYLIB_NAME_ON_DARWIN=ON (default)
```

Bootstrap: Apple Clang + Xcode SDK on `macos-15`; system libc++/libSystem
(libc++ ABI v1). Expected payload files: `bin/llvm-config`, `bin/llvm-tblgen`,
`bin/clang`, `bin/clang++`; `lib/libLLVM.23.1.dylib` (+ symlink),
`lib/libclang-cpp.23.1.dylib` (+ symlink), `lib/libclang.dylib`;
`include/{llvm,llvm-c,clang,clang-c}`, `lib/cmake/{llvm,clang}`,
`lib/clang/23/include`; `share/`/resource headers as installed. Complete
install tree (static archives stay because `LLVMExports.cmake` refers to them).
ABI contract: `mcpp:c++-abi=libc++`, `mcpp:c-abi=libSystem`. Mach-O
self-containment gate: `LC_LOAD_DYLIB` only `/usr/lib`, `/System`, or kit-local
`@rpath`/`@loader_path`; `minos <= 14.0`; ad-hoc signature; key tools run.

**Windows x86_64 (industry-standard static baseline + attempted shared DLL
superset).** Source build of the same digest with the same projects/targets and
RTTI on, plugins on, external optional deps off, tests/examples/docs off:

- **Baseline (guaranteed fallback; see §8.1 for how it is produced)**: static component libraries
  (`LLVM*.lib` + clang static `.lib`s) and the shared C API DLLs
  (`LLVM-C.dll`/`LLVM-C.lib`, `libclang.dll`/`libclang.lib`) — the vcpkg /
  upstream Windows convention; `LLVM_BUILD_LLVM_C_DYLIB=ON` (check how the
  chosen compiler spells it), `LLVM_ENABLE_PLUGINS=ON`,
  `LLVM_EXPORT_SYMBOLS_FOR_PLUGINS=ON` if the Clang-plugin probe needs
  executable symbol export; complete headers, `lib/cmake/{llvm,clang}`,
  `bin/llvm-config.exe`, `bin/llvm-tblgen.exe`, `bin/clang.exe`,
  `bin/clang++.exe`, `lib/clang/23/include`, `lib/clang/23/lib/windows` if
  produced. This baseline fixes the upstream archive's RTTI-off / missing
  targets / plugins-off gaps while keeping the Windows-standard link shape.
- **Attempted superset (a separate configuration, spike-gated; the static
  component libs are still installed beside the DLLs, but `llvm-config
  --shared-mode` reports `shared` and the CMake exports link the DLL)**:
  `LLVM_BUILD_LLVM_DYLIB=ON` + `LLVM_BUILD_LLVM_DYLIB_VIS=ON` +
  `LLVM_DYLIB_EXPORT_INLINES=ON` + `LLVM_LINK_LLVM_DYLIB=ON` +
  `CLANG_LINK_CLANG_DYLIB=ON`, built with `clang-cl` + `lld-link` (LLVM 23
  CMake refuses `LLVM_BUILD_LLVM_DYLIB` under MSVC; the docs call the option
  unavailable on Windows, so this is explicitly the non-standard experimental
  path). Expected additions: unified `LLVM.dll` + import lib, `clang-cpp.dll`
  + import lib; `LLVM-C` C API exported in `LLVM.dll` or a separate
  `LLVM-C.dll`; plugins on. If the probe passes, `llvm.dev`/`llvm.libclang`
  use the shared pair like Linux/macOS. If it fails (exports, `clang-cpp`,
  hosted runner limits), the baseline static kit stands as the recorded
  Windows shape, with the reduced parity documented (no unified shared
  `libLLVM.dll`/`clang-cpp.dll`; C++ API link interface generated from
  `llvm-config`/CMake data; plugin test gated or built through
  `LLVM_EXPORT_SYMBOLS_FOR_PLUGINS`).
- Compiler/CRT: build with `clang-cl` (prefer `xim:llvm@23.1.3` installed in
  an isolated home; record exact version) or the runner MSVC toolset (record
  choice + toolset/SDK); MSVC ABI so static libs and DLLs interoperate with
  mcpp's default `x86_64-windows-msvc` consumers; dynamic CRT (`/MD`,
  `CMAKE_MSVC_RUNTIME_LIBRARY=MultiThreadedDLL` / `LLVM_USE_CRT_RELEASE=MD`);
  `LLVM_PARALLEL_LINK_JOBS=1`. ABI contract:
  `mcpp:c++-abi=msvc-stl`, `mcpp:c-abi=ucrt`.
- Complete install tree; top directory `llvm-dev-23.1.3`.

**Why not just repack upstream archives**: §1.2 — RTTI off, no shared
`libLLVM`, Windows plugins off and different target set. **Why attempt the
superset**: `llvm.dev`/`llvm.libclang` parity (one link flag per library,
plugin loading through `clang-cpp.dll`) is much simpler and matches Linux/
macOS and MSYS2's shared approach; if it works, the same install tree still
contains the industry-standard static libs and C API DLLs as an alternative
for CMake/static consumers. The draft release's probe logs decide whether the
superset is part of the published claim.

### D2 — Reusable packaging CI + draft release review/storage + local gitany supplement

**Decision status**: confirmed — the reusable workflow only builds, probes,
scrubs and fills the review draft release. Final publication is manual; the
GitCode counterpart is always supplemented locally with `gitany` from the
reviewed bytes (no automatic publish job and no `publish.py` change).

**Reusable workflow** (permanent, on `main`, e.g.
`.github/workflows/res-build-native.yml`; trigger `workflow_call` and
`workflow_dispatch`, never `pull_request_target`):

- Inputs: `what` (e.g. `llvm-dev`, `libllvm`), `version` (`23.1.3`), `platforms`
  (default both `macosx-arm64` and `windows-x86_64`), `draft_repo`
  (`xlings-res/<what>` default), `draft_tag` (review-only tag, e.g.
  `review-<what>-<version>`; must not equal the final release tag), `script`
  / `args` so other native-host resources can reuse it.
- `build` job (matrix: `macos-15` arm64, `windows-2022` x86_64; timeout 360
  min; no secrets): checkout, record tool versions (Xcode/SDK, clang-cl/MSVC
  toolset, Windows SDK, cmake, ninja, python), run the packaging script
  (`tools/res/graphics/build-llvm-family-native.py` initially; a general
  contract for the workflow), run contract assertions + native compile/link/
  run probes, scrub/scan build-machine paths, pack archive + `.sha256` +
  `README.provenance`, upload as Actions artifacts (short-lived) and as build
  outputs for the review job.
- `review-draft` job (needs build; `environment: xlings-res-publish`; only
  this job holds `XLINGS_RES_TOKEN`): create/ensure the **GitHub draft
  release** at `github.com/<draft_repo>` tag `<draft_tag>` via `gitany`
  (`release create --draft true` / `release edit --draft true` if it
  exists), upload the archives and `.sha256` sidecars, verify digests by API
  and read-back, attach a release body with commit, run ids, tool versions and
  probe summary (no local paths/usernames). Draft releases are visible only
  to maintainers and `release get --latest` ignores them; they keep artifacts
  for review after Actions artifact retention and are not used by recipes.
  An existing draft may be updated with new bytes only if the name/digest is
  the same or the tag is marked as a review tag; final release tags are never
  touched here.
- `publish` stays manual: no final-release or GitCode secret in the workflow
  beyond the draft review upload. This keeps build/review separate from
  immutable final publication (the `res-build` model).

**Review and final publication procedure** (operational, §3): download from
the draft release, review assets/sidecars/probe logs; add assets (never
replace) to the final GitHub release tag `23.1.3` on
`github.com/xlings-res/<package>`; from a local machine use `gitany` only to
ensure the GitCode repository and release tag `23.1.3`, upload the same bytes
+ `.sha256` sidecars to the org resolved by `tools/mirror_orgs.py` (existing
project keeps its org, e.g. `xlings-res/llvm-dev`; new projects go to
`xlings-res-1`…`-4`, e.g. `xlings-res-1/<pkg>`), read back both hosts and
compare byte-for-byte; record the admission note; delete the draft release
after review/publication (or retain it explicitly as a review record).
`tools/res/publish.py` and `res-build` stay unchanged; their Linux-only
artifact/arch flow is not extended for native platforms in this supplement.

**Runner-capacity gate**: hosted runners have bounded disk/CPU and 6-hour job
limits; the Linux factory notes ~30 GB free for a full LLVM build. Measure in
the reusable workflow; mitigations: Release/no-debug, clang-only project,
`LLVM_INCLUDE_TESTS/EXAMPLES/BENCHMARKS/DOCS=OFF`, limited targets,
`LINK_JOBS=1`, building only needed components/targets. If a hosted runner
cannot hold it, record the measured limit and use a self-hosted/CN runner or
a reduced-scope kit; do not claim parity without the probes.

**Script output contract** (both platforms): asset name
`llvm-dev-23.1.3-<platform>-<arch>.tar.gz|zip` (and matching `libllvm`
runtime asset names), top directory `llvm-dev-23.1.3` / `libllvm-23.1.3`,
`.sha256` sidecar, `README.provenance` inside, platform contract assertions
(D1), exit codes 0/1/3 as in `.agents/tools/README.md`. `tools/res/inputs.txt`
provides the source digest. No build-machine identity in any file or release
body.

### D3 — xim-pkgindex changes (all 23.1.3 infrastructure)

`pkgs/l/llvm-dev.lua`:

- `platform_versions_diverge = true` with a comment: Linux lists `20.1.7.1`,
  `22.1.8`, `23.1.3`; macOS/Windows start at `23.1.3` (20.1.7.1 is mesa's
  bundle; no macOS/Windows 22.1.8 kit). Keep existing Linux entries
  byte-for-byte.
- `archs = {"x86_64", "aarch64", "arm64"}`.
- `xpm.macosx` and `xpm.windows`: `["latest"] = { ref = "23.1.3" }` and
  `["23.1.3"]` with GLOBAL/CN URLs and published digests:
  - `llvm-dev-23.1.3-macosx-arm64.tar.gz`
  - `llvm-dev-23.1.3-windows-x86_64.zip`
- `extensions.autoupdate.resources`: add macOS/Windows URL templates (GLOBAL
  and CN); add `divergence = "platform"`; keep `verify = "sha256-sidecar"`.
- `install()`: keep payload-root discovery (directory containing
  `lib/libclang-cpp.*` or platform contract marker); branch on
  `pkginfo.platform()` / `os.host()`:
  - Linux: unchanged checks + `selfcontain.seal` (ELF-only);
  - macOS: assert `bin/llvm-config`, `bin/llvm-tblgen`, `bin/clang`,
    `bin/clang++`, `lib/libLLVM*.dylib`, `lib/libclang-cpp*.dylib`,
    `lib/libclang.dylib`, `lib/cmake/llvm/LLVMConfig.cmake`,
    `lib/cmake/clang/ClangConfig.cmake`, `include/llvm/IR/Module.h`,
    `include/clang/Basic/Version.h`, `lib/clang/23/include/stddef.h`; do not
    call ELF `selfcontain.seal`;
  - Windows: assert the platform names from the built kit (shared DLLs when
    the superset passed: `bin/LLVM.dll`, `lib/LLVM.lib`, `bin/clang-cpp.dll`,
    `bin/libclang.dll`, `lib/libclang.lib`; static baseline: `LLVM*.lib`,
    `clang*.lib`, `bin/LLVM-C.dll`, `lib/LLVM-C.lib`, `bin/libclang.dll`,
    `lib/libclang.lib`; always: `bin/llvm-config.exe`, `bin/llvm-tblgen.exe`,
    `bin/clang.exe`, `bin/clang++.exe`, headers, CMake configs, resource
    headers); branch selects which contract set to assert based on the
    payload's own contents, not the host alone.
- `config()`/`uninstall()`: unchanged (release anchor, no programs/shims).
- Tests `tests/l/test_llvm_dev.py`: static assertions for macOS/Windows
  entries/digests/autoupdate/platform divergence; platform-aware verify tests
  (expected file lists, `.dylib`/`.dll`, `llvm-config`/`llvm-config.exe`,
  targets/RTTI/shared-or-static assertion matching the published kit shape);
  remove blanket Linux skips where the platform runner can execute; keep
  Linux coverage.
- Docs: update `.agents/docs/llvm-dev.md` (platform table, asset names and
  digests, ABI/deps, macOS deployment target, Windows static/shared shape,
  runtime closure, what ran where).

`pkgs/l/libllvm.lua` (runtime companion, now in scope for completeness):

- Keep Linux entries unchanged; add `xpm.macosx` and `xpm.windows` 23.1.3
  entries with GLOBAL/CN URLs + digests and autoupdate templates:
  - macOS: `libllvm-23.1.3-macosx-arm64.tar.gz` — `lib/libLLVM.23.1.dylib`
    from the same build as the kit, `@loader_path`/relocatable install name;
  - Windows: `libllvm-23.1.3-windows-x86_64.zip` — published **only if the
    shared shape passes** (D10): the unified `LLVM.dll` (plus `LLVM-C.dll` if
    present) from the same build; `deps.runtime = { "xim:vcruntime" }` (D11).
    If only the static shape exists there is no Windows `libllvm` entry and the
    gap is recorded as N/A with the reason; `LLVM-C.dll` stays in the kit and is
    never published under a `libllvm` name.
- `install()` branch by platform: macOS `lib/libLLVM*.dylib` assertion;
  Windows `LLVM.dll` / `LLVM-C.dll` assertion; skip ELF `selfcontain.seal`
  off Linux. `exports.runtime.libdirs` / `sysroot.declare_libs` remain
  Linux-focused; add Windows/macOS runtime path declaration as supported by
  xlings (verify; on Windows runtime DLL placement follows mcpp/subos rules,
  not ELF RPATH).
- Tests: `tests/l/test_libllvm.py` platform-aware verify tests (Mach-O
  soname/dependencies/no build paths; PE exports/imports/no build paths;
  Linux unchanged), static assertions for new entries/autoupdate.

Other xim packages: `llvm`, `llvm-tools`, `libcxx-headers` already cover the
23.1.3 line on all three platforms; no action beyond keeping their tests
green.

### D4 — mcpp-index bindings (`llvm.dev` and `llvm.libclang`)

Descriptors:

- Add `macosx = { ref = "linux" }` and `windows = { ref = "linux" }` to
  `pkgs/l/llvm.dev.lua` and `pkgs/l/llvm.libclang.lua` (same anchor
  URL/digest and same build-only `xim:llvm-dev@23.1.3`; `check_xpm_form` rule
  2: versions stated once, refs inherit versions/deps when none stated).
  `latest` stays `23.1.3`.
- Update descriptor comments, descriptions and generated skill sheets:
  Linux x86_64/aarch64, macOS arm64, Windows x86_64; per-platform ABI
  (`libstdc++`/`glibc`, `libc++`/`libSystem`, `msvc-stl`/`ucrt`); Windows
  shape (shared DLL when published, static fallback, C API DLLs); kit refuses
  mismatched C++ ABI graphs.

Install hooks (both):

- Rewrite with `xim.libxpkg.fs` / `path` (`fs.list`, `fs.read`, `fs.copy`,
  `fs.symlink`, `fs.mkdir`, `fs.is_file`, `fs.is_dir`); no POSIX shell
  (`ln`, `find`, `io.popen`) in hooks. Confirm the client floor for these
  APIs (documented since libxpkg 0.0.68).
- Platform detection via `pkginfo.platform()` (linux/macosx/windows) with
  `os.host()` fallback.
- Contract files asserted per platform:
  - `llvm.dev`:
    - Linux: `include/llvm/IR/Module.h`, `include/llvm-c/Core.h`,
      `lib/libLLVM.so`, `lib/libLLVM.so.23.1`, `lib/cmake/llvm/LLVMConfig.cmake`,
      `bin/llvm-config`, `bin/llvm-tblgen`;
    - macOS: same headers, `lib/libLLVM*.dylib` (expected `libLLVM.23.1.dylib`),
      `lib/cmake/llvm/LLVMConfig.cmake`, `bin/llvm-config`, `bin/llvm-tblgen`;
    - Windows (shared shape): same headers, `bin/LLVM.dll` + `lib/LLVM.lib`
      (exact names asserted from the built kit), `lib/cmake/llvm/LLVMConfig.cmake`,
      `bin/llvm-config.exe`, `bin/llvm-tblgen.exe`; (static baseline):
      `LLVM*.lib` component libs, `bin/LLVM-C.dll` + `lib/LLVM-C.lib`,
      same headers/CMake/tools.
  - `llvm.libclang`:
    - Linux: existing files (`libclang-cpp.so*`, `libclang.so*`,
      `clang-c/Index.h`, `ClangConfig.cmake`, `bin/clang`, `bin/clang++`,
      `lib/clang/23/include/stddef.h`);
    - macOS: `include/clang`, `include/clang-c`,
      `lib/libclang-cpp.23.1.dylib` (+ symlink), `lib/libclang.dylib`,
      `lib/cmake/clang/ClangConfig.cmake`, `bin/clang`, `bin/clang++`,
      `lib/clang/23/include/stddef.h`;
    - Windows (shared): `include/clang`, `include/clang-c`,
      `bin/clang-cpp.dll` + import lib, `bin/libclang.dll` +
      `lib/libclang.lib`, `lib/cmake/clang/ClangConfig.cmake`,
      `bin/clang.exe`, `bin/clang++.exe`, `lib/clang/23/include/stddef.h`;
      (static baseline): clang static `.lib`s, `bin/libclang.dll` +
      `lib/libclang.lib`, same headers/CMake/tools; plugin support depends on
      the probe/export-symbols build.
- Farm layout `mcpp_generated/llvm_dev/{include,lib,lib/cmake,bin}` and
  `mcpp_generated/llvm_libclang/{include,lib,lib/cmake,bin}`:
  - POSIX/macOS: `fs.symlink`;
  - Windows: no dependency on `ln` or symlink privilege (Developer Mode/admin).
    Use directory junctions (`mklink /J`) / hard links (`mklink /H`) on the
    same volume, falling back to `fs.copy` for headers/import libs/DLLs;
    headers are ~40 MB LLVM + ~35 MB Clang, so copy fallback is bounded but
    DLLs/tools should be linked/junctioned where possible. Verify as non-admin
    in Windows CI; record the mechanism in the skill/doc. If the available
    libxpkg API cannot express it cleanly, that is an owning-repo question,
    not a reason to shell out to a host tool.
- Generated `mcpp.toml` (host-specific, written by `install()`):
  - Linux: unchanged (`requires = ["mcpp:c++-abi=libstdc++",
    "mcpp:c-abi=glibc"]`; `ldflags = ["-L...", "-lLLVM"]`; runtime dirs;
    `llvm.libclang` depends `llvm.dev` and links `-lclang-cpp`).
  - macOS: `requires = ["mcpp:c++-abi=libc++", "mcpp:c-abi=libSystem"]`;
    shared `-lLLVM` / `-lclang-cpp`; `[runtime] runtime_search_dirs` /
    `link_library_dirs` at the farm lib; tools via `mcpp::dep_dir(...)/.../bin`.
  - Windows: `requires = ["mcpp:c++-abi=msvc-stl", "mcpp:c-abi=ucrt"]`.
    Shared shape: `[runtime] libraries = ["LLVM"]` / `["clang-cpp"]` +
    `link_library_dirs` (exact spelling verified on the Windows client);
    static shape: generate the link interface from the kit's build data
    (`llvm-config --libs --system-libs`, plus the clang component list for
    `llvm.libclang`, verified/ordered by the packaging probe) into
    `ldflags`/`link_library_dirs`; `runtime_search_dirs` points at the farm
    `bin` for DLL placement (`place-dlls`) for C API DLLs and shared C++ DLLs.
    `llvm.libclang` depends on `llvm.dev` on every platform. Keep
    `agent_skill_doc`, `mcpp` floor required by the used keys, and the empty
    runtime dependency side for `xim:llvm-dev`.
  - Skills/docs: per-platform scope/ABI table, Windows DLL placement/CRT,
    macOS deployment target; retain Linux commands and the `llvm.dev` vs
    `llvm.libclang` decision sheet.

Examples and acceptance members (`llvm-dev`, `llvm-libclang`,
`llvm-libclang-cmake`):

- Widen `[target.'cfg(os = "linux")'.dependencies]` to `cfg(any(linux,
  macos, windows))` or per-OS blocks; set `[toolchain]` per platform
  (`linux = "gcc@16.2.0"`; `macos = "llvm@23.1.3"`; `windows = "llvm@23.1.3"`,
  with MSVC present on the `windows-2022` runner).
- Portability: `llvm_api.cpp` guard on `_WIN32`/`__APPLE__`, no POSIX-only
  headers; `clang_api.cpp` platform shims for locating `libclang-cpp`
  (macOS `dladdr`, Windows `GetModuleHandleEx`/`GetModuleFileName` or
  equivalent), executable path (`/proc/self/exe`, `_NSGetExecutablePath`/
  `proc_pidpath`, `GetModuleFileName`), plugin suffix (`.so`/`.dylib`/`.dll`),
  clang tool name (`clang`/`clang.exe`), process id (`getpid`/`_getpid`),
  Windows argv-safe invocation instead of POSIX shell quoting;
  `plugin/clang_check_plugin.cpp` builds on macOS/Windows and exports the
  plugin registry symbol in the DLL (or uses the static placeholder only if a
  gate is red); `llvm-libclang-cmake` widens `cfg`/build.mcpp target guard and
  verifies `find_package(LLVM 23.1 CONFIG REQUIRED)`/`find_package(Clang CONFIG
  REQUIRED)` and exported targets (`LLVM`/`clang-cpp` for shared; component
  targets for static fallback) on macOS/Windows.
- Assertions: LLVM/Clang 23.1; targets include X86/AMDGPU/SPIRV;
  `llvm-config --has-rtti` = YES; `--shared-mode` matches the published shape
  (shared on Linux/macOS/shared-Windows, static on static-Windows);
  `llvm.dev`-only binary has no clang-cpp dependency; `llvm.libclang` has it
  (shared) or links clang components (static); farm-only paths; no host
  fallback.
- Docs `docs/llvm-dev.md`, `docs/zh/llvm-dev.md` and `.agents/docs` note
  updated for three platforms, ABI, farm mechanics and the Windows shape.
- CI: existing `validate.yml` macOS/Windows workspace legs exercise widened
  members once assets/recipes are published; no workflow edit needed for that
  matrix.

### D5 — libc++ on Windows (`mcpplibs/libcxx` tag `23.1.3.1`, feature-gated)

**Scope**: Windows **MSVC ABI** (`x86_64-windows-msvc`, clang-cl + UCRT +
MSVC toolset) first; `windows-gnu` already has llvm-mingw libc++ through
`xim:mingw-w64-sysroot` (and `std-freestanding` uses
`xim:libcxx-headers@23.1.3`), so it is not duplicated now. Tag `23.1.3.1` is a
packaging revision on the 23.1.3 line (`23.1.3` tag/entry immutable; files
under `llvm/` remain upstream-pure `llvmorg-23.1.3`).

**Feature gate and upstream-fix policy (confirmed direction)**:

- The Windows MSVC-ABI support is carried as an **opt-in package feature**
  `windows-msvc-abi` (default off) in `mcpplibs/libcxx` `23.1.3.1`: the name
  states the ABI because `windows-gnu` uses Itanium ABI (already provided by
  `xim:mingw-w64-sysroot`). Enabling the feature selects the Windows win32
  sources, MSVC-ABI configuration and build flags; leaving it off preserves
  the existing Linux/macOS/iOS behaviour and defaults. The manifest's platform
  claim does not silently include Windows before the feature is verified;
  Windows consumers enable `features = ["windows-msvc-abi"]` explicitly.
  `mcpp.toml` carries a comment that the **default switches to MSVC ABI only
  after upstream `mcpp` supports it** (fix #1100 released); before that the
  feature is opt-in and the default remains the existing platforms/ABI.
- The known `mcpp` engine defect is **not fixed in this round**. A `mcpp` issue
  is filed with the reproduction and expected behaviour (`graph_runtime_compile_flags`
  must keep MSVC PE's SEH/native TLS); no local `mcpp` code change or index
  workaround is made. Until that fix is released, the feature-gated Windows
  path is not advertised as working and CI keeps it as a probe (not a green
  claim).
- Once the upstream `mcpp` fix is released, the **already published
  `23.1.3.1` package contains the Windows implementation**, so enabling
  `windows-msvc-abi` works without a new libcxx tag or repack; the index/CI
  switches the example from probe to required and updates the platform claim;
  the default ABI switches to MSVC only then, as noted in the manifest comment
  (never while `mcpp` lacks the fix).
  This is the “feature controls it, upstream fix unlocks it” path: no
  reimplementation is needed after `mcpp` lands the fix.
- `windows-gnu` remains the existing, non-gated libc++ route via
  `xim:mingw-w64-sysroot`; it is an independent verification item, not this
  feature.

**`mcpplibs/libcxx` changes**:

- `mcpp.toml`: declare `[features] windows-msvc-abi = { ... }` (default off;
  comment: “default switches to MSVC ABI only after upstream mcpp support
  lands” — no premature default switch) and move the Windows-specific
  sources/config contribution into that feature; the
  package's platform metadata remains Linux/macOS/iOS until the engine fix
  unlocks and verifies the feature (or records Windows as feature-claimed,
  not default). When active, the feature adds:
  - sources `llvm/libcxx/src/support/win32/compiler_rt_shims.cpp`,
    `locale_win32.cpp`, `support.cpp`, `thread_win32.cpp` (and any
    Windows-only files the probe finds); keep shared exclusions
    (`cxa_noexception.cpp`, `stdlib_new_delete.cpp`, `int128_builtins.cpp`);
  - the **libc++abi subset for MSVC ABI is a probe gate**: determine on a
    Windows runner which libcxxabi units are needed/valid with clang-cl on
    `x86_64-windows-msvc` (MSVC exception handling uses vcruntime/
    `exception_msvc.ipp`; Itanium `cxa_personality`/`cxa_exception` units may
    be excluded or compiled per probe; do not copy the Linux list);
  - cxxflags: keep `-nostdinc++`, `-D_LIBCPP_BUILDING_LIBRARY`,
    `-D_LIBCXXABI_BUILDING_LIBRARY`, `-DLIBCXX_BUILDING_LIBCXXABI`, visibility
    disable defines, `-fexceptions -frtti`, `-w`, section flags; drop/guard
    POSIX-only flags (`-funwind-tables`, `-fvisibility=hidden` if
    unsupported/ignored on the Windows driver); no `-D_GNU_SOURCE`;
  - `__config_site`: Windows configuration (per-OS generated dir selected by
    Windows target include dirs, or verified common file):
    `_LIBCPP_HAS_THREADS=1`, explicit `_LIBCPP_HAS_THREAD_API_WIN32=1`,
    `_LIBCPP_HAS_RANDOM_DEVICE=1` (`rand_s`), `_LIBCPP_HAS_FILESYSTEM=1`,
    `_LIBCPP_ABI_VERSION=1`; MSVC-ABI selection: `_LIBCPP_ABI_MICROSOFT` auto
    (or `_LIBCPP_ABI_FORCE_MICROSOFT=1`), vcruntime headers/types (do not set
    `_LIBCPP_NO_VCRUNTIME` on the MSVC-ABI row unless the probe proves it
    required; that define belongs to the no-vcruntime/MinGW configuration);
  - std module: `generated/std.cppm` / `std.compat.cppm` must precompile with
    clang-cl; verify `-x c++-module`/`.cppm` handling and `std-module-flags`
    on the Windows driver;
  - link/runtime: `provides = ["hosted-standard-library",
    "mcpp:c++-abi=libc++"]`, `requires = ["mcpp:compiler=llvm"]`; engine
    links the package objects with `-nostdlib++`; any system libs the probe
    needs (e.g. `bcrypt`, `advapi32`) are declared in Windows build metadata,
    not assumed from the host.
- Probe acceptance: `import std`; `std::unordered_map<std::string,int>`;
  `std::atomic<int>`; `std::filesystem`; `std::thread`/mutex;
  `random_device`; exceptions; a C++20 consumer; shared/static link
  behavior; packed ABI tag and `mcpp why` report the graph layer.
- Repo CI: add Windows MSVC-ABI probe job (build + run the example rows) and
  keep existing Linux/macOS/iOS rows green; tag `23.1.3.1`; mirror the tag
  archive to `gitcode.com/mcpp-res/libcxx` (and update the descriptor URLs).

**`mcpp` core prerequisite (issue only in this round)**:

- A `mcpp` issue is filed in `mcpp-community/mcpp` (#1100) with: location
  `modules/toolchain-model/src/model.cppm` `graph_runtime_compile_flags`;
  reproduction on `x86_64-windows-msvc` with graph libc++ (`-fdwarf-exceptions`
  rejected with `invalid exception model 'dwarf'`, `-femulated-tls` would call
  `__emutls_get_address` absent from the MSVC CRT); expected behaviour (MSVC PE
  keeps SEH + native TLS; the two flags stay on non-MSVC PE rows); test
  suggestion; references to the `libcxx` README probe and the mcpp design note.
- **No `mcpp` code change is made in this round**; issue
  https://github.com/mcpp-community/mcpp/issues/1100 records it and the local
  patch branch is reverted; indexed work does not depend on a local patch. The `windows-msvc-abi` feature
  is prepared so the upstream fix is the only remaining unlock; after the fix
  release the feature path works without another libcxx revision. A later
  `mcpp` PR checks `clang.cppm`'s `stdlibId`/std-module probing and
  `distribution.cppm`'s PE `graphCxxRuntime` path for the hosted MSVC row
  (`-nostdlib++` spelling accepted by clang-cl, no MSVC STL pulled in).

**`mcpp-index`**:

- `pkgs/l/llvm.libcxx.lua`: add `["23.1.3.1"]` to the `linux` version table
  (GLOBAL/CN tag archive URLs + sha256 after the new tag/mirror; `macosx`/
  `windows` inherit via `ref = "linux"`); keep `23.1.3`, `22.1.8.3/.2/.1`
  entries/digests unchanged. Update the header comment: `23.1.3.1` carries the
  **opt-in `windows-msvc-abi` feature** (default off; documented as waiting on the
  `mcpp` fix), while `23.1.3` remains un-Windows.
- Add a Windows-gated example member (or extend one with a `cfg(windows)`
  block) depending on the feature-gated form:
  `llvm.libcxx = { version = "23.1.3.1", features = ["windows-msvc-abi"] }`,
  under `[toolchain] default = "llvm@23.1.3"`, running `import std` plus
  containers/threads/atomics/filesystem probes; keep `llvm-libcxx-patch`
  intact. Update `docs`/skill note.
- ABI separation: Windows `llvm.dev`/`llvm.libclang` kit is `msvc-stl` and
  refuses libc++ graphs; a libc++ project on Windows uses `llvm.libcxx`
  without the `llvm-dev` kit (or a future libc++-built kit flavour, out of
  scope).

### D6 — Completeness inventory and other infrastructure

- `llvm.compiler-rt-builtins@23.1.3`: descriptor already lists `linux` with
  `macosx = { ref = "linux" }`, `windows = { ref = "linux" }`; the source
  package is host-compiled. Add/confirm Windows host coverage (workspace
  member/platform check or an explicit verification note) so the 23.1.3
  infrastructure inventory has no unverified `ref`; no new version expected.
- `xim:libcxx-headers@23.1.3`: one text archive, all platforms — unchanged.
- `std-freestanding@0.5.2`: Windows dependency already pinned to
  `xim:libcxx-headers@23.1.3` — unchanged.
- `xim:llvm@23.1.3`, `xim:llvm-tools@23.1.3`: all three platforms already —
  unchanged.
- `llvm.libcxx` older entries and `llvm.compiler-rt-builtins` older entries
  stay immutable; no platform backfill for 22.1.8/20.1.7.1.
- No `llvm-dev` 23.1.6/23.1.8, no Windows arm64, no macOS x86_64.

### D7 — ABI, version and runtime consistency matrix

| Platform / arch | Kit asset(s) | `c-abi` | `c++-abi` | Runtime / link shape | Bootstrap | Notes |
|---|---|---|---|---|---|---|
| Linux x86_64/aarch64 | existing `llvm-dev-23.1.3-linux-<arch>.tar.gz`, `libllvm-23.1.3-linux-<arch>.tar.gz` | `glibc` >= 2.44 | `libstdc++` (gcc-runtime >= 15) | shared `libLLVM.so.23.1` + `libclang-cpp.so.23.1` + `libclang.so.23.1`; `$ORIGIN`/ELF closure | GCC 15.1/16.2 | unchanged |
| macOS arm64 | `llvm-dev-23.1.3-macosx-arm64.tar.gz`, `libllvm-23.1.3-macosx-arm64.tar.gz` | `libSystem` | `libc++` (v1, system) | shared `libLLVM.23.1.dylib`, `libclang-cpp.23.1.dylib`, `libclang.dylib`; `@loader_path`/`@rpath`; min macOS 14.0 | Apple Clang + Xcode SDK | Unix/Homebrew habit; Mach-O self-containment gate |
| Windows x86_64 (kit) | `llvm-dev-23.1.3-windows-x86_64.zip` | `ucrt` | `msvc-stl` | baseline: static `LLVM*.lib` + clang `.lib`s + `LLVM-C.dll`/`libclang.dll` + CMake/llvm-config; superset if probe passes: + `LLVM.dll`/`clang-cpp.dll` + import libs; DLL placement via `runtime_search_dirs`; `/MD` CRT + declared VC redistributable closure | clang-cl/MSVC + MSVC toolset/SDK | industry-static baseline + attempted shared superset; exact file set asserted by build probe |
| Windows x86_64 (`libllvm` runtime) | `libllvm-23.1.3-windows-x86_64.zip` | `ucrt` | `msvc-stl` | shared `LLVM.dll` when the shared shape passes; otherwise **not published, recorded N/A** (§8.2; `LLVM-C.dll` stays in the kit) | same build | not equivalent to `libLLVM.so`; declares `xim:vcruntime` (§8.3) |
| Windows x86_64 (libc++ row) | `llvm.libcxx@23.1.3.1` (source package; `23.1.3` unchanged) | `ucrt` | `libc++` (MSVC ABI, graph) | source objects linked into program (`-nostdlib++`, graph std module) | `llvm@23.1.3` clang-cl + MSVC toolset/SDK | requires mcpp engine exception/TLS fix; separate from `llvm-dev` kit (`msvc-stl`) |
| Windows GNU (`x86_64-windows-gnu`) | existing `xim:mingw-w64-sysroot` + `llvm@23.1.3` | `ucrt` | `libc++` (llvm-mingw base) | base sysroot libc++ | existing | already covered; unchanged |

Rules: published version entries/assets never change; new platform assets are
added to the existing `23.1.3` release tags (distinct names); `llvm.libcxx`
uses new tag/version `23.1.3.1`; `llvm-dev` stays build-only and out of
runtime closures; kit and runtime companion of a platform/version come from
the same build; upstream #2116 stays a project-side patch option; no index
workaround.

### D8 — Asset hygiene and dependency closure (hard gate)

Two independent requirements apply to every packaged asset; either failing
blocks the workflow before draft-release upload and blocks accepting that
digest into a recipe.

**No build-machine paths**

- Build Release without debug info (`-g0`/no `.pdb`, including static archive
  members) and prefix-map source/build/install roots at compile time where
  supported; neutralise paths in generated text files (`lib/cmake/llvm/*`,
  `lib/cmake/clang/*`, `*.pc`, `llvm-config` compiled-in paths).
- Forbidden anywhere in the archive: absolute source/build/staging/home/temp/
  runner-workspace paths, drive-rooted Windows paths, usernames, hostnames,
  e-mail addresses, IPs or tokens. Standard OS loader paths (`/usr/lib`,
  `/System`, Windows system directories) are allowed only where the platform
  ABI requires them; builder-local paths are not.
- Checked surfaces: Mach-O and PE binaries/DLLs/tools, import and static
  libraries, debug sections, `LC_RPATH`/install names, CMake config/export
  targets, `llvm-config` output, pkg-config/text configs, generated headers,
  `README.provenance`, `.sha256` sidecars and draft-release notes.
- Platform tooling: Mach-O `otool -L`/`vtool`/`strings` path scan (and
  `install_name_tool` only if relocation is needed); PE import/export walk
  (`llvm-readobj`/`dumpbin`/`strings`, `/Brepro`, `/pathmap`) with PDBs
  excluded; a host-agnostic scanner fails on any match. `README.provenance`
  contains source digest, configuration, tool version numbers, target list
  and verification summary only.

**No build-machine or undeclared dependencies**

- A payload may load/use only: platform/system components allowed by its
  contract (macOS `/usr/lib`/`/System` and system libc++/libSystem; Windows
  OS UCRT/OS DLLs plus an explicitly closed VC runtime), files shipped inside
  the payload, or packages declared as `xim:` deps / mcpp `requires`/provides.
- Not allowed: references to the bootstrap compiler/Xcode/MSVC/SDK/LLVM
  install trees, build-time Python/CMake/Ninja, cached downloads, host
  `/usr/local`, Homebrew/MacPorts, MSYS2/MinGW/Strawberry or profile paths.
  Build-only inputs (bootstrap LLVM/clang-cl, MSVC toolset, CMake, Ninja,
  Python) are never runtime dependencies and must not appear in imports,
  exported targets, `llvm-config --system-libs` output or hook execution.
- Do not bundle unrelated or undeclared libraries; the complete LLVM install
  tree is kept because `LLVMExports.cmake` requires it, but no third-party
  runtime extras, toolchain copies or build caches travel with it. Any bundled
  runtime (for example a VC runtime DLL, if chosen) must be explicitly decided,
  declared, licensed and verified in the gate.
- Hooks use only libxpkg/xim APIs and declared xim packages; no host `ln`,
  `find`, `tar`, `cmake`, `python`, `clang` or `patchelf` reliance.
- Verification: full import/`DT_NEEDED`/`LC_LOAD_DYLIB` walk compared with the
  declared closure and allowed system set; consumer probes run from an
  isolated home with cleared environment; `llvm-config
  --cxxflags/--ldflags/--system-libs` point inside the payload or allowed
  system paths; payload manifest diff shows only the kit install tree (no
  build tree/cache leftovers).

**Private-information hygiene**: this design document, PR descriptions, logs
and release notes contain relative repository paths, placeholders (`$HOME`,
`$XLINGS_HOME`, `<tmp>`, `<user>`) and public identifiers only — no local
absolute paths, usernames, hostnames, e-mail addresses, IPs or tokens. Scan
before committing/posting and clean logs before pasting them.

---

## 3. Reusable packaging CI, draft release and publication (operational detail)

1. **Merge the reusable workflow and packaging script first** (reviewed
   maintainer-scope PR in `openxlings/xim-pkgindex`, on `main`; it touches
   `.github/**` and `tools/**`, so only a maintainer may make this change):
   reusable native-host build workflow (`workflow_call` + `workflow_dispatch`,
   pinned action SHAs, build job without secrets, review-draft job only in the
   protected `xlings-res-publish` environment) and the platform packaging
   script (`tools/res/graphics/build-llvm-family-native.py`); Linux factory path untouched. A temporary draft PR
   can exercise the build-only checks before merge if needed, but the reusable
   workflow on `main` is the deliverable.
2. **Dispatch a build** for `23.1.3` with `what` = `llvm-dev` / `libllvm`,
   platforms `macosx-arm64` + `windows-x86_64`, `draft_repo` =
   `xlings-res/<what>`, `draft_tag` = a review-only tag (e.g.
   `review-<what>-23.1.3`, never `23.1.3`). The workflow:
   - builds from `llvm-project-23.1.3.src.tar.xz` checked against
     `tools/res/inputs.txt`;
   - records tool versions;
   - runs contract assertions and native compile/link/run probes (including
     LLVM/Clang API and, where the probe passes, plugin load);
   - scrubs/neutralises build-machine paths and scans for local paths,
     usernames, hostnames, e-mail addresses, tokens;
   - packs top-directory `llvm-dev-23.1.3` / `libllvm-23.1.3` archives,
     `.sha256` sidecars, `README.provenance`;
   - uploads assets + sidecars into the **GitHub draft release** and attaches
     run ids/probe summary in its notes.
3. **Review from the draft release**: list/download assets via `gitany`/GitHub
   UI; verify sidecar digests, archive file list, provenance, no build paths,
   Mach-O/PE structure and native probe logs; decide the published Windows
   shape (shared superset vs static baseline) from the probe result.
4. **Publish GLOBAL**: add the accepted assets + `.sha256` sidecars (never
   replace existing Linux assets) to `github.com/xlings-res/<what>` release tag
   `23.1.3` with `gitany`; verify API digest. `tools/res/publish.py` and
   `res-build` are not changed.
5. **Supplement GitCode locally with `gitany`**: from a local machine with
   GitCode credentials, ensure the repository and release tag `23.1.3`
   (`tools/xpkg_ci.resolve_gitcode_repo` / `ensure_mirror_repos`, org chosen
   by `tools/mirror_orgs.py`: existing `llvm-dev`/`libllvm` projects keep
   `xlings-res`; a new project goes to `xlings-res-1`…`-4`, e.g.
   `xlings-res-1/<what>`), upload the same bytes + `.sha256` sidecars with
   `gitany asset upload`, download both hosts and compare by content; write
   the admission note with digests (the recipe digests are copied from the
   read-back record). No workflow job runs this step; it is always the local
   `gitany` supplement.
6. **Clean up**: delete the draft review release after review/publication with
   `gitany release delete --yes` (or keep it explicitly as an archived review
   record); never promote the draft tag to `latest`. Then open the
   implementation PRs (one concern each, with the published digests) and merge
   only after each repository's required CI is green — see §3.1.

### 3.1 PR and CI merge sequence (repository conventions)

Each repository keeps its own rules; no PR mixes repositories or unrelated
concerns, and no change is pushed directly to `main` or merged with red CI.

**Order of work**

1. Upstream `mcpp` engine fix (**not a PR of this work**; tracked by issue
   #1100; prerequisite only for *claiming* the Windows libc++ MSVC-ABI row):
   `graph_runtime_compile_flags` PE exception/TLS flags. Nothing below waits
   for it except step 7's claim.
2. `mcpplibs/libcxx` PR for the feature-gated (`windows-msvc-abi`, default
   off) Windows MSVC-ABI support; after green CI and merge, create immutable
   tag `23.1.3.1` and publish its mirror; verify consumers (Linux/macOS/iOS
   unchanged, feature off).
3. `xim-pkgindex` maintainer-scope PR: reusable native packaging workflow +
   platform packaging script (`.github/**`/`tools/**`). Merge green to `main`.
4. Dispatch the reusable workflow → draft release → review → final GitHub
   release by `gitany` → local `gitany` GitCode supplement (§3 steps 3–5).
   Assets must be public and read back before recipe PRs can pass install CI.
5. `xim-pkgindex` recipe PRs (one per package or one clean pair if the
   maintainer agrees): `llvm-dev` macOS/Windows 23.1.3 entries/hooks/tests/docs
   and `libllvm` macOS/Windows 23.1.3 entries/hooks/tests, with verified
   published digests.
6. `mcpp-index` PR for `llvm.dev`/`llvm.libclang` macOS/Windows descriptors,
   hooks, manifests, skills, examples and docs (after the xim kit is
   published).
7. `mcpp-index` PR for `llvm.libcxx@23.1.3.1` descriptor/example after the
   `mcpp` fix release and the `libcxx` `23.1.3.1` tag/mirror exist.

**`xim-pkgindex` PR rules (`.agents/skills/pr-workflow/SKILL.md`, `xpkg-creater`)**

- Branch from latest `main`; commits `<type>(<scope>): <description>`;
  conventional PR title; one concern per PR.
- Contributors may edit `pkgs/<own>`, `tests/<own>`, own package note and
  relevant docs; `.github/**`, `libs/**`, `tools/**`, `index-compat.json`,
  `tests/lib/**`, `tests/fixtures/**`, `docs/specs/**` only by a maintainer
  when the task is about them (hence step 3 is maintainer-scope).
- Write/update the xpkg from the spec-2 template (`docs/specs/xpackage-template.lua`),
  keep published entries immutable, declare `platform_versions_diverge = true`
  with platform divergence comment, update `.agents/docs/llvm-dev.md`
  (platform/asset/digest/ABI/hygiene sections), add static/verify tests for
  the new platform entries and keep Linux entries unchanged.
- PR description per template: what/platforms/arches; resources tier/version/
  mirror/sha256 and how checked; environment impact; what ran and what did
  not; `latest` movement if any; `Authorship: ai-and-human` (agents); no
  `--label`; no private info in text/logs.
- Required CI before merge: `plan`, `required`, `ci_xpkg_test`
  static-and-isolation and index-registration, `install` on each claimed
  platform (Linux/macOS/Windows), site check; plus local isolated-home
  install/verify/uninstall tests. Fix locally, push new commits, do not
  force-push reviewed PRs; maintainer merges (squash). If CI itself is broken,
  report the log link and leave `.github/**` alone.

**`mcpp-index` PR rules (`.agents/skills/add-mcpp-index-package/SKILL.md`,
`docs/repository-and-schema.md`, `docs/automatic-updates.md`)**

- Branch from `main`; one concern per PR; maintainer merges; PR description
  states the package shape, mirror, features and verification.
- Descriptors under `pkgs/l/` follow the Form A shape; existing versions,
  URLs, mirrors, SHA256 values and comments stay unchanged; new version
  `23.1.3.1` uses the new libcxx tag/mirror; no README/site updates for an
  ordinary package PR; `.xpkgindex.json` only when needed.
- Test projects are workspace members (`tests/examples/llvm-dev`,
  `llvm-libclang`, `llvm-libclang-cmake`, plus Windows libc++ member) added
  to root `mcpp.toml` `[workspace].members`; every member has assertions that
  can fail; per-platform gates via `[target.'cfg(...)']` only where genuinely
  unsupported (the LLVM members claim all three platforms).
- Verify locally with the mcpp version pinned in `.github/workflows/validate.yml`
  (`env.MCPP_VERSION`): `mcpp xpkg parse`, repo lints, and actually run
  `mcpp test -p <member>`; update `.agents/docs` design/verification note.
- Required CI before merge: `validate.yml` selective `workspace (linux|
  macos|windows)` jobs selecting the changed members on all three platforms,
  `lint` (including `mcpp xpkg parse`), `mirror-cn-reachable`; wait green and
  fix locally; do not edit `.github/**` for a package PR.

**Design document and artifact privacy gate**

- This document uses only public repo/org names, relative paths and
  placeholders; run a privacy scan (local absolute paths, usernames,
  hostnames, e-mail addresses, IPs, tokens) before every commit/PR update and
  clean pasted logs first. Draft-release notes and `README.provenance` follow
  the same rule; artifacts are scanned for build-machine paths in D8.

---

## 4. Verification and acceptance matrix

| Check | Where | Covers |
|---|---|---|
| Static lints / descriptor parsing (`check_xpm_form`, `check_arch`, `check_revision`, parity, mirror URLs, duplicate versions) | local Linux; CI | changed descriptors |
| Reusable packaging CI build + contract probes (`llvm-config --version/--targets-built/--has-rtti/--shared-mode`, `clang --version`, IR/AST/plugin probes, import/Mach-O scans, path scrub) | `macos-15`, `windows-2022` via reusable workflow | native kit payloads and shape decision |
| Asset hygiene scan: no build-machine paths in binaries/static libs/CMake/`llvm-config`/provenance; import walk equals declared deps + allowed system set; isolated consumer probes | reusable workflow + xim/mcpp test runs | D8 asset hygiene and dependency closure |
| Draft release review read-back; final release + GitCode read-back and byte comparison | local/GitHub + local machine with `gitany` | review storage, GLOBAL/CN identity, sidecars |
| Repository PR checks: xim-pkgindex `plan`/`required`/`ci_xpkg_test`/platform `install`/site; mcpp-index selective workspace legs `linux|macos|windows`, `lint`, `mirror-cn-reachable`; PR template + `Authorship: ai-and-human` | GitHub CI on each PR | PR/CI merge compliance |
| `pytest tests/l/test_llvm_dev.py tests/l/test_libllvm.py -m "static or isolation"` and platform lifecycle/verify | local Linux + xim-pkgindex CI install matrix on Linux/macOS/Windows | recipes, install/uninstall, kit files, runtime companion |
| mcpp-index lints + workspace members `llvm-dev`, `llvm-libclang`, `llvm-libclang-cmake` on Linux GCC/LLVM legs | mcpp-index CI | native + CMake lanes on Linux (regression) |
| Same members on `macos-15` and `windows-2022` workspace legs | mcpp-index CI | native + CMake lanes on macOS/Windows (shared or static shape asserted) |
| `llvm.libcxx` `23.1.3.1` probes on Windows + Linux/macOS regressions | libcxx CI + mcpp-index Windows leg | libc++ MSVC ABI + engine exception/TLS fix |
| `llvm.compiler-rt-builtins@23.1.3` Windows host verification | mcpp-index CI / targeted test | 23.1.3 infrastructure inventory closure |
| Not run: Linux aarch64 mcpp examples, Windows arm64, macOS x86_64, local macOS/Windows execution | recorded as not run | documented gaps |

Every PR states the reusable CI run, draft release, what ran natively, what
was verified only from archive metadata locally, and what was not run.

---

## 5. Open implementation gates, risks and non-goals

### 5.1 Gates

1. **macOS kit build**: shared family build on `macos-15`; `libLLVM.23.1.dylib`
   + `libclang-cpp.23.1.dylib` + `libclang.dylib` + headers/CMake/tools;
   `llvm-config` reports 23.1.3, `X86 AMDGPU SPIRV`, RTTI YES, shared;
   Mach-O scan clean; min macOS 14.0; probes pass; no build paths.
2. **Windows kit build**: static baseline (RTTI ON, targets, plugins, static
   libs + C API DLLs) builds and passes probes on `windows-2022`; the clang-cl
   shared superset (`LLVM.dll` + `clang-cpp.dll` + import libs) is attempted
   and its go/no-go recorded; exact file set asserted; runner time/disk
   measured; CRT model and VC runtime closure decided and verified.
3. **Windows runtime closure (D11)**: `/MD` VC runtime DLLs are never bundled;
   `libllvm` declares `xim:vcruntime`, kit consumers use the MSVC toolset they
   already build with; the scanner's VC-runtime allowance is tied to that
   declaration; PE imports scan clean; no undeclared host dependency.
4. **Reusable workflow and draft release**: workflow_call + workflow_dispatch
   only on main; build jobs have no secrets; review-draft job runs in the
   protected environment; draft release tag distinct from final tags; assets
   and sidecars verified by digest; no draft leaks into `latest`/autoupdate;
   workflow is reusable for another native resource.
5. **Scrub/privacy on Mach-O/PE**: no local absolute paths, usernames,
   hostnames, e-mail addresses or tokens in payloads, provenance, draft release
   body, docs or PR text; `llvm-config`/CMake/static-archive path
   neutralization on Mach-O/PE; design document scanned clean before commit.
6. **xim recipes and runtime companion**: `llvm-dev`/`libllvm` macosx/windows
   entries install/uninstall cleanly in isolated homes on their runners;
   platform hooks assert the right file set; Linux entries byte-identical;
   `platform_versions_diverge`/autoupdate lints pass.
7. **mcpp-index cross-platform hooks/farm**: hooks use available libxpkg APIs;
   macOS symlink farm and Windows no-privilege farm work; generated manifest
   keys accepted by pinned mcpp per platform; ABI `requires` rejects wrong
   graphs before compilation.
8. **Native/CMake lanes**: macOS and Windows consumers link against the
   published kit shape (shared pair where present; static baseline link
   interface/CMake components otherwise); `llvm.dev` binary has no clang-cpp
   dependency; `llvm.libclang` links/loads its plugin (or the plugin gate's
   recorded reduction); CMake finds `LLVM_DIR`/`Clang_DIR` and targets.
9. **libc++ Windows**: `mcpplibs/libcxx` tag `23.1.3.1` compiles with clang-cl
   on `x86_64-windows-msvc`; std module precompiles; `import std`/containers/
   threads/atomics/filesystem/random_device/exceptions probes link and run;
   ABI/config and libcxxabi subset documented.
10. **mcpp engine fix (external gate; released in 2026.12.20.1, see §8.13)**: issue #1100 is
    filed with reproduction and expected behaviour. The Windows claim for
    `llvm.libcxx@23.1.3.1` opens only after an upstream release confines the PE
    exception/TLS flags to non-MSVC rows and graph libc++ on
    `x86_64-windows-msvc` passes target side, headers, std module,
    `-nostdlib++`/link, report and ABI tag. Until then the feature is a probe,
    never a green claim.
11. **GitCode supplement**: resolved org/repo (`xlings-res` existing,
    `xlings-res-1`… shard for new), assets + `.sha256` sidecars uploaded by
    `gitany` locally, downloaded and compared byte-for-byte against GitHub and
    the build artifact; admission record written.
12. **Completeness closure**: every 23.1.3 infrastructure row in §1.1 verified;
    `llvm.compiler-rt-builtins` Windows host check closed; no unpublished
    23.1.3 gap.
13. **Asset hygiene and dependency closure (D8)**: automated scans fail on any
    build-machine path across binaries, static libraries, CMake exports,
    `llvm-config`, provenance and sidecars; full import walk equals declared
    `xim:`/mcpp closure + allowed system components; Windows VC runtime/UCRT
    closure explicit; hooks depend only on libxpkg/xim APIs and declared
    packages; isolated-home consumer probes pass with clean environment.
14. **PR/CI merge compliance (§3.1)**: one-concern PRs in the agreed order;
    xim-pkgindex maintainer-scope workflow/script PR, recipe PRs with required
    checks green; mcpp-index PRs with selective macOS/Windows workspace legs,
    lint, mirror check and PR template/Authorship; mcpp/libcxx PRs green;
    nothing private in descriptions, logs or the design document.

### 5.2 Risks

- Windows shared DLL superset is an upstream-test/experimental option
  (`LLVM_BUILD_LLVM_DYLIB_VIS`); exports/clang-cpp/plugin interaction may fail
  — baseline static kit is then the published Windows shape and the reduced
  parity must be recorded, not hidden.
- Static Windows C++ API/Clang plugins need generated link lists and
  `LLVM_EXPORT_SYMBOLS_FOR_PLUGINS`/plugin build path; could be brittle — the
  shared superset is the simpler parity path if it passes.
- Hosted macOS/Windows runner disk/time may not hold a full LLVM build;
  measure early; trim components/targets or use self-hosted/CN runners.
- Windows CRT/VC runtime closure and C++ ABI across DLL/static boundaries
  (`/MD` vs `/MT`, MSVC STL version).
- macOS deployment target/Xcode SDK libc++ symbols, ad-hoc signing,
  rpath/install-name hygiene; no `patchelf`/`readelf`.
- `mcpp` engine MSVC-row assumptions (`graph_runtime_compile_flags`, std
  module probing, PE `-nostdlib++`, distribution contracts) may need more
  than the one known fix.
- Windows no-privilege farm and libxpkg API floor.
- libc++ `23.1.3.1` source/config/probe outcome (libcxxabi MSVC subset, vcruntime
  vs `_LIBCPP_NO_VCRUNTIME`, std module with clang-cl).
- Draft release/review lifecycle and token scope; final publication
  immutability; GitCode org cap/shard resolution and upload resumability.
- Updater `latest`/resource divergence for future versions lacking a
  macOS/Windows asset (`divergence = "platform"` + `platform_versions_diverge`).
- Build-machine paths or builder-only dependencies leaking through generated
  CMake exports, `llvm-config`, static-archive debug info, Windows import
  libraries or provenance; D8's scan gates and isolated-home checks catch
  regressions before publication.
- PR/CI sequencing: recipe install checks cannot pass until the published
  assets are readable on both hosts; dependent libc++ entry cannot land until
  the `mcpp` fix release and `libcxx` `23.1.3.1` mirror exist.

### 5.3 Non-goals

- Windows arm64, macOS x86_64, cross-compilation kits.
- LLVM 23.1.6/23.1.8 platform entries or 20/22 backfill; only 23.1.3
  completeness (plus the `23.1.3.1` libc++ packaging revision).
- MLIR/lld/lldb dev libraries, backends beyond `X86;AMDGPU;SPIRV`, building
  LLVM as an mcpp package.
- Changing `xim:llvm`/`xim:llvm-tools` toolchain payloads or `openkal-*`.
- Shipping `llvm-dev`/`xim:llvm-dev` in a runtime closure; a dedicated
  `libclang-cpp` runtime package.
- A source-pinned `llvm.libcxx` for `windows-gnu` (llvm-mingw sysroot already
  supplies libc++).
- Index workarounds for #2116 or for the mcpp engine fix.
- Automatic GitCode publication from CI, or extending `tools/res/publish.py` /
  `res-build` for native platforms; GitCode is always supplemented locally
  with `gitany` from reviewed bytes.

---

## 6. Multi-angle self-review

### 6.1 Platform/industry alignment

- **Finding**: revision 1 treated clang-cl shared DLL as the Windows target;
  the survey shows this is not the Windows-MSVC industry norm (upstream docs
  say the dylib option is unavailable on Windows; official/vcpkg ship static
  + C API DLLs; MSYS2 only does shared on GNU ABI). **Resolution**: D1 makes
  the static kit the Windows baseline (from source with RTTI/targets/plugins
  fixed) and the shared DLL an attempted superset in the same tree; probe
  decides the published shape; recipes/bindings assert the shape actually
  published rather than assuming parity.
- **Finding**: macOS shared + RTTI ON matches Homebrew/Fedora; no change.
- **Finding**: `libc++` on Windows MSVC ABI is an opt-in graph layer, not the
  Windows default; Windows GNU libc++ is already via the mingw sysroot.
  **Resolution**: D5 states both and does not try to replace MSVC STL as
  default.

### 6.2 Packaging CI, draft release and supply chain

- **Finding**: draft-PR CI cannot be a reusable workflow (workflow_dispatch
  unavailable on PR branches) and artifacts expire. **Resolution**: permanent
  reusable workflow on main (`workflow_call`/`workflow_dispatch`), build jobs
  secretless, review-draft job in protected environment uploading to a
  dedicated GitHub draft release with a review tag distinct from `23.1.3`.
- **Finding**: draft release tag could collide with the existing `23.1.3`
  release or be picked up by `latest`/autoupdate. **Resolution**: review-only
  tag prefix (`review-*`), draft=true (gitany `release get --latest` ignores
  drafts), final publication adds assets to `23.1.3`; delete/retain drafted
  release explicitly after publication.
- **Finding**: reusable workflow could be abused via PR-controlled code or
  secrets. **Resolution**: only main-triggered `workflow_dispatch`/
  `workflow_call`; build job no secrets; upload job holds token; pinned action
  SHAs; no `pull_request_target`; artifact verification by digest; provenance
  commit dirty rejected.
- **Finding**: `publish.py` artifact/arch naming is Linux-centric
  (`res-<what>-<version>-<arch>`, linux filter in `take_from_github`).
  **Resolution (confirmed)**: do not extend `publish.py`/`res-build` for this
  supplement. The flow is reusable packaging workflow + dedicated draft
  release; final GitHub assets are added by `gitany`; GitCode resources are
  supplemented locally with `gitany` only, read back and compared.
- **Finding**: `llvm-dev` already has published assets on tag `23.1.3`;
  adding assets must not replace. **Resolution**: gate requires add-only via
  digest-checked uploads; existing Linux asset names/bytes untouched.

### 6.3 ABI, runtime and mcpp boundaries

- **Finding**: Windows static baseline vs `libllvm` runtime package semantics;
  a static kit has no `libLLVM.dll`. **Resolution**: D1 superset attempt
  provides `LLVM.dll`; fallback `libllvm` Windows ships `LLVM-C.dll` and its
  note/skill says C API runtime only, not the `libLLVM.so` equivalent.
- **Finding**: Windows shared DLL built with clang-cl has non-standard ABI
  caveats (MSVC STL across DLL boundary, `/MD` runtime). **Resolution**:
  baseline `/MD` matching mcpp default, record toolset/SDK; publish probe
  evidence; do not silently claim static/shared interchangeability.
- **Finding**: `llvm.libcxx` on Windows MSVC ABI hits a real mcpp engine bug
  (`-fdwarf-exceptions` on every PE; also `-femulated-tls`), not just a package
  gap. **Resolution**: D5 lists the fix in `mcpp` as a prerequisite gate with
  tests; no index workaround.
- **Finding**: kit bindings (`llvm.dev`/`llvm.libclang`) Windows ABI is
  `msvc-stl`; `llvm.libcxx` provides `libc++`; mixing refused. **Resolution**:
  explicit in matrix/skill/docs; same separation as Linux libstdc++/libc++.
- **Finding**: static Windows C++ API link interface and plugin loading are
  uncertain. **Resolution**: gates require either a passing shared superset or
  a verified generated static link interface + export-symbols plugin build;
  otherwise the plugin gate records a documented reduction.

### 6.4 libc++ Windows

- **Finding**: Windows-specific `__config_site` values differ from Linux/macOS
  (thread API, ABI detection) and a single global generated config could
  misconfigure headers. **Resolution**: per-OS generated config directory
  selected by target include dirs, or verified shared config; probe-gated.
- **Finding**: libcxxabi MSVC subset/vcruntime choice unknown. **Resolution**:
  probe on Windows; do not copy Linux source list; `_LIBCPP_NO_VCRUNTIME`
  decision recorded; 23.1.3.1 immutable tag + no regression to 23.1.3.
- **Finding**: `llvm.libcxx.lua` already has `windows = { ref = "linux" }`, so
  adding a new version inherits Windows URL mapping; existing 23.1.3 entry
  must not gain Windows claim implicitly. **Resolution**: new version entry
  `23.1.3.1`; old tag's manifest lacks Windows; docs state exact pin.

### 6.5 Testing, completeness and documentation

- **Finding**: Linux aarch64 example coverage absent; Windows arm64/macOS
  x86_64 out of scope; local host is Linux. **Resolution**: explicit not-run
  matrix; native runners are the evidence; Linux aarch64 remains xim kit tests.
- **Finding**: `llvm.compiler-rt-builtins` descriptor's Windows ref was never
  explicitly verified on Windows. **Resolution**: D6 gate closes/records it in
  the completeness inventory.
- **Finding**: privacy/path leaks possible in provenance, draft release body,
  test logs, PR text or the design document. **Resolution**: D8 scans
  Mach-O/PE/static-lib/CMake/`llvm-config` payloads, neutralises builder paths,
  records no identities in provenance/notes; design document uses relative
  paths/placeholders only and is scanned before commits and PRs; pre-posting
  log cleanup in every PR.

### 6.6 Token/economic and operational

- **Finding**: LLVM source builds on two hosted runners per version are
  expensive; caching between runs is limited. **Resolution**: reusable
  workflow scoped to 23.1.3 (no repeated per-PR builds); builds only on
  dispatch/review; `LLVM_GFX_REUSE`-like reuse not assumed on hosted runners;
  record times and consider self-hosted/CN runner if needed.
- **Finding**: GitCode uploads can hit 401/quota; a new package may land in a
  shard org. **Resolution**: local `gitany` uploads are re-runnable;
  `tools/mirror_orgs.py` resolves org (existing `xlings-res`, new projects
  `xlings-res-1`…); recipes CN URLs must use the resolved org; read back.

### 6.7 Asset hygiene, dependency closure and PR/CI integration

- **Finding**: path scrubbing on ELF does not cover Mach-O/PE specifics
  (exported CMake targets, `llvm-config` compiled-in paths, PE static/import
  libraries, debug info) and build-time toolchains can leak into runtime
  closure. **Resolution**: D8 makes path and dependency scans a hard gate
  before draft upload and before any digest enters a recipe; checks binaries,
  static libs, CMake configs, `llvm-config`, provenance and sidecars; verifies
  imports equal declared `xim:`/mcpp closure + allowed system components;
  Windows VC runtime/UCRT closure is explicit; payload carries only the kit
  install tree and no builder caches or extra libraries.
- **Finding**: a contributor PR cannot edit the reusable workflow/script
  (`.github/**`, `tools/**` are maintainer scope), and mixing workflow, recipe
  and index changes in one PR violates one-concern rules; recipe install CI
  cannot pass before assets are published. **Resolution**: §3.1 defines the
  order (engine fix → libcxx tag/mirror → maintainer workflow/script PR →
  dispatch/draft/review/publish/local `gitany` → xim recipe PRs → mcpp-index
  PRs), keeps one concern per PR, and requires each repo's own PR template,
  `Authorship`, local verification and green required CI before merge.
- **Finding**: mcpp-index package PRs must not rewrite READMEs or migrate old
  versions, must use the CI-pinned mcpp for local tests, and must have
  selective macOS/Windows workspace legs run the LLVM members. **Resolution**:
  §3.1 encodes these rules; old versions/URLs/digests stay immutable; tests
  are workspace members with real assertions; no `.github/**` edits in package
  PRs; CI `lint`, selective workspace, and mirror check must be green.
- **Finding**: GitCode publication in CI would require extra secrets and
  duplicate publication paths. **Resolution (confirmed)**: only the local
  `gitany` supplement writes GitCode CN assets; the reusable workflow's only
  write step is the review draft release on GitHub; design doc, PR text, logs
  and assets are scanned for private information.

---

## 7. Implementation plan and dependency graph

Work is split into small deliverables that can each merge through their own
repository's PR CI. A task is `blocked` only by a real external dependency
(native runner/asset publication or an upstream release); code that can be
written and tested locally is done before that boundary.

### 7.1 Work breakdown

| ID | Deliverable | Repo / scope | Depends on | Verification gate | Initial status |
|---|---|---|---|---|---|
| IP-0 | Design + implementation plan (this document) | `xim-pkgindex` docs | none | privacy scan; content review | done |
| IP-1 | Reusable native packaging workflow (`res-build-native.yml`) + native LLVM family build script + asset hygiene scanner (D8) + draft-release uploader | `xim-pkgindex` `.github/**`, `tools/**`, `tests/` (maintainer-scope PR) | IP-0 | Python tests pass; workflow YAML parsed; native dispatch still needs PR merge/runner | implemented locally; PR pending; amended by D9 (shape legs, log upload) and D12 (ref guard) before merge |
| IP-2 | `mcpp` issue only: report PE graph-runtime flags on MSVC with graph libc++ (no `mcpp` code change in this round) | `mcpp-community/mcpp` issue #1100 | IP-0 | issue has reproduction, expected behaviour, test suggestion; local branch reverted | done (#1100) |
| IP-2b | upstream `mcpp` engine fix (non-MSVC PE exception/TLS flags + tests) | `mcpp` upstream | IP-2 | upstream issue fixed/released | external blocker |
| IP-3 | `libcxx` `23.1.3.1`: feature-gated `windows-msvc-abi` implementation (default off; win32 sources/config, libcxxabi subset probe, std module) | `libcxx` | IP-0 for feature scaffolding; IP-2b for claiming Windows | feature probe on Windows; existing Linux/macOS/iOS rows green; tag/mirror | feature-gated design defined; no `libcxx` code change yet; Windows claim blocked on IP-2b |
| IP-4 | Native asset build dispatch → dedicated GitHub draft release (macOS arm64 + Windows x86_64 `llvm-dev` + `libllvm`) | `xim-pkgindex` workflow (post-merge) | IP-1 merged to `main` | reusable workflow job logs, contract probes, D8 scans, draft read-back | blocked on IP-1 merge/runner dispatch; starts with the configure-only + reduced-target dry run (D9), then the full legs |
| IP-5 | Review draft assets; publish final GitHub `23.1.3` assets (add-only) + local `gitany` GitCode supplement and read-back | local/CN publication step | IP-4 | review checklist, dual-host byte comparison, admission record | blocked on IP-4 |
| IP-6 | `xim:llvm-dev@23.1.3` macOS/Windows entries, hooks, tests, docs | `xim-pkgindex` recipe PR | IP-5 | static/isolation tests + platform install/verify/uninstall CI | blocked on IP-5 (digests) |
| IP-7 | `xim:libllvm@23.1.3` macOS/Windows entries, hooks, tests | `xim-pkgindex` recipe PR | IP-5 | static/isolation tests + platform install/verify/uninstall CI | blocked on IP-5 (digests) |
| IP-8 | `mcpp-index` `llvm.dev@23.1.3` / `llvm.libclang@23.1.3` macOS/Windows descriptors, cross-platform hooks/farms, manifests, skills, examples, docs | `mcpp-index` PR | IP-6, IP-7 | lint + `mcpp xpkg parse` + selective workspace legs on Linux/macOS/Windows + mirror check | blocked on IP-6/IP-7 |
| IP-9 | `mcpp-index` `llvm.libcxx@23.1.3.1` feature-gated entry + Windows example (`features = ["windows-msvc-abi"]`, default off) | `mcpp-index` PR | IP-3 tag/mirror; Windows claim after IP-2b | lint + existing rows; Windows feature probe; active gate after IP-2b | feature entry can be prepared; claim blocked on IP-2b |
| IP-12 | optional `windows-gnu` libc++ verification using existing `xim:mingw-w64-sysroot` + `llvm@23.1.3` (no `llvm.libcxx` source package) | `mcpp-index` / docs | Windows runner | Windows GNU member/docs; no `mcpp` change | planned after assets |
| IP-10 | 23.1.3 completeness closure (`llvm.compiler-rt-builtins` Windows host check, final matrix, design notes) | `mcpp-index` / docs | IP-6..IP-9 | full 23.1.3 matrix verified; no unpublished gap | blocked on IP-8/IP-9 |
| IP-11 | PR/CI merge sequence and final verification report | all repos | each deliverable | every required check green; report lists what ran and what did not | in progress |

### 7.2 Dependency graph

```text
IP-0 (design + plan)
  ├── IP-1 (reusable workflow + scripts + hygiene scanner)
  │     └── IP-4 (dispatch build → draft release)
  │           └── IP-5 (review → GLOBAL + local gitany GitCode)
  │                 ├── IP-6 (xim llvm-dev macOS/Windows)
  │                 │     └── IP-8 (mcpp-index llvm.dev / llvm.libclang)
  │                 └── IP-7 (xim libllvm macOS/Windows)
  │                       └── IP-8
IP-6..IP-8 ──► IP-10 (completeness closure) ──► IP-11 (PR CI + final report)

IP-2 (mcpp issue only, #1100) ──(upstream fix)──► IP-2b
  └── IP-3 (libcxx 23.1.3.1 windows-msvc-abi feature; prepared now, claim after IP-2b)
        └── IP-9 (mcpp-index llvm.libcxx@23.1.3.1 feature-gated entry/example)
IP-5 ──► IP-12 (optional windows-gnu libc++ verification via mingw sysroot)
```

### 7.3 Execution boundaries

- **Locally implementable now (Linux host)**: IP-1 workflow/scripts/scanner
  and its tests; feature-gated `libcxx` / descriptor scaffolding; documentation
  and checklists that do not need unknown digests; **no `mcpp` code change**
  (IP-2 is issue-only; its local patch was reverted).
- **Needs a native macOS/Windows runner or published asset**: IP-3 feature
  probe, IP-4 build, IP-6/IP-7 digests and lifecycle runs, IP-8/IP-9/IP-12
  native CI.
- **Needs upstream `mcpp` fix**: IP-2b; enabling/claiming the `windows-msvc-abi`
  feature in CI and docs (IP-3/IP-9) uses the already prepared package; no new
  libcxx tag is needed once the feature is published.
- **Needs maintainer/repository action**: merging the `.github/**`/`tools/**`
  workflow PR, dispatching the reusable workflow, writing final assets to
  GitHub/GitCode and merging each PR after green CI.
- No step invents digests, marks a skipped/native check as passed, or edits
  `.github/**` from a package PR.

### 7.4 Local implementation status (2026-12-18)

Implemented locally in the `xim-pkgindex` working tree (not yet committed or
pushed; all are the maintainer-scope IP-1 deliverable):

- `.github/workflows/res-build-native.yml` — reusable native workflow
  (`workflow_dispatch` + `workflow_call`, platform matrix plan job, secretless
  build jobs on `macos-15`/`windows-2022`, protected review-draft job uploading
  assets and sidecars to a review-only draft release via `gitany`).
- `tools/res/graphics/build-llvm-family-native.py` — macOS shared / Windows
  static-baseline-or-shared-superset native LLVM family builder, contract and
  native compile/link/run probes, path scrubbing, hygiene scan, archive and
  `.sha256` packaging, provenance writing.
- `tools/res/graphics/check-asset-hygiene.py` — D8 scanner: build-machine/private
  path detection (reports offsets without echoing matched text) and Mach-O/PE
  dependency-closure checks (system/payload/VC-runtime allowlist, external
  imports fail).
- `tools/res/publish_draft_release.py` — draft-release-only uploader with
  review-tag validation, sidecar verification, add-only upload and API digest
  read-back.
- `tests/test_asset_hygiene.py`, `tests/test_native_llvm_build.py`,
  `tests/test_publish_draft_release.py` — 15 local tests, all passing;
  workflow YAML parsed. Native macOS/Windows build dispatch has not run
  (requires committing/merging the maintainer-scope workflow and dispatching
  on a runner).

`mcpp` side: issue #1100 filed; the local patch was reverted and no `mcpp`
working-tree change remains. Nothing in `libcxx`, `mcpp-index`, or the xim
recipes has been changed yet.

---

## Appendix A — 23.1.3 completeness matrix after this supplement

| Artifact | Linux | macOS arm64 | Windows x86_64 | Source/build |
|---|---|---|---|---|
| `xim:llvm@23.1.3` | x86_64/aarch64 | yes | yes | existing upstream carve |
| `xim:llvm-tools@23.1.3` | x86_64/aarch64 | yes | yes | existing upstream carve |
| `xim:llvm-dev@23.1.3` | x86_64/aarch64 (existing) | **new** | **new** | source build of `llvm-project-23.1.3`; reusable native CI |
| `xim:libllvm@23.1.3` | x86_64/aarch64 (existing) | **new** | **N/A**: no shared libLLVM on 23.1.3 (D10, §8.10) | same build as kit |
| `xim:libcxx-headers@23.1.3` | yes | yes | yes | text archive, unchanged |
| `llvm.dev@23.1.3` | yes | **new** | **new** | binding of `xim:llvm-dev@23.1.3` |
| `llvm.libclang@23.1.3` | yes | **new** | **new** | binding of same kit; depends `llvm.dev` |
| `llvm.libcxx@23.1.3.1` | yes | yes | **feature-gated** (`windows-msvc-abi`, default off; claim after mcpp #1100) | `mcpplibs/libcxx` tag `23.1.3.1`; `23.1.3` unchanged |
| `llvm.compiler-rt-builtins@23.1.3` | source | `ref = "linux"` | `ref = "linux"` (verify) | source package, unchanged version |
| `llvm.libcxx@23.1.3` | yes | yes | not claimed | immutable |
| `llvm.compiler-rt-builtins` older | yes | ref | ref | immutable |

## Appendix B — Reusable workflow sketch (illustrative)

> Revision 5 note: the implemented `.github/workflows/res-build-native.yml` is
> authoritative. It differs from this sketch: it has a `plan` job that turns the
> `platforms` input into the runner matrix, takes `platforms` and `script`
> inputs on both triggers, declares `XLINGS_RES_TOKEN` as a `workflow_call`
> secret, uploads only `out/`, and its `review-draft` job runs
> `tools/res/publish_draft_release.py` (see §8.4 for the branch restriction the
> token job needs).

```yaml
name: res-build-native (reusable native packaging)
on:
  workflow_dispatch:
    inputs:
      what: { type: string, default: "llvm-dev" }
      version: { type: string, default: "23.1.3" }
      draft_tag: { type: string, default: "review-llvm-dev-23.1.3" }
      draft_repo: { type: string, default: "xlings-res/llvm-dev" }
  workflow_call:
    inputs:
      what: { type: string, required: true }
      version: { type: string, required: true }
      draft_tag: { type: string, required: true }
      draft_repo: { type: string, required: true }
      script: { type: string, required: true }
permissions:
  contents: read
jobs:
  build:
    strategy:
      fail-fast: false
      matrix:
        include:
          - { platform: macosx, arch: arm64, runner: macos-15 }
          - { platform: windows, arch: x86_64, runner: windows-2022 }
    runs-on: ${{ matrix.runner }}
    timeout-minutes: 360
    steps:
      - uses: actions/checkout@<pinned>
      - name: Build, probe, scrub and pack
        run: <run the packaging script for matrix platform/arch into dist/>
      - uses: actions/upload-artifact@<pinned>
        with:
          name: ${{ inputs.what }}-${{ inputs.version }}-${{ matrix.platform }}-${{ matrix.arch }}
          path: dist/
          if-no-files-found: error

  review-draft:
    needs: build
    environment: xlings-res-publish   # only job holding the write token
    runs-on: ubuntu-latest
    steps:
      - uses: actions/download-artifact@<pinned>
      - name: Upload to the review-only draft release (never the final tag)
        env:
          GITANY_TOKEN_GITHUB: ${{ secrets.XLINGS_RES_TOKEN }}
        run: |
          # gitany release create --draft true <draft_tag> on github.com/<draft_repo>
          # gitany asset upload dist/*.tar.gz dist/*.zip dist/*.sha256
          # verify sidecars and read back; attach probe summary in notes
```

The workflow is generic (inputs `what`/`version`/`script`); `llvm-dev` and
`libllvm` invoke it with their platform script. Final publication and GitCode
supplementation stay outside the workflow (local review + `gitany`), as in §3.

## Appendix C — Verification commands (planned)

```text
# xim-pkgindex static / lifecycle / verify
pytest tests/l/test_llvm_dev.py tests/l/test_libllvm.py -m "static or isolation"
bash .github/scripts/check-revision.sh
bash .github/scripts/check-dep-namespace.sh
bash .github/scripts/check-arch.sh
pytest tests/test_platform_version_parity.py -q

# reusable native packaging CI (main dispatch):
#   workflow_dispatch with what=llvm-dev/libllvm, version=23.1.3,
#   draft_repo=xlings-res/<what>, draft_tag=review-<what>-23.1.3
#   -> GitHub draft release with assets + .sha256 + probe summary

# local review and publication (GLOBAL with gitany; GitCode locally with gitany):
#   download draft assets -> verify .sha256 -> review
#   add assets (never replace) to github.com/xlings-res/<what> tag 23.1.3
#   resolve org (tools/mirror_orgs.py) -> gitcode.com/<org>/<what> tag 23.1.3
#   gitany asset upload <files> -T 23.1.3 (both hosts), read back & compare
#   asset hygiene scan (D8): paths in binaries/static libs/CMake/llvm-config/
#   provenance; import walk equals declared closure + allowed system set

# PR/CI merge gates (each repo, green before merge):
#   xim-pkgindex: plan, required, ci_xpkg_test static-and-isolation +
#     index-registration, platform install jobs, site check; PR template +
#     Authorship: ai-and-human; maintainer-scope workflow/script PR first
#   mcpp-index: validate.yml lint (xpkg parse), mirror-cn-reachable,
#     selective workspace (linux|macos|windows) members llvm-dev,
#     llvm-libclang, llvm-libclang-cmake, libcxx windows member
#   mcpp: engine flags fix + tests green; libcxx: 23.1.3.1 CI green, tag/mirror
#   design doc/PR/log privacy scan before posting
```

---


## 8. Revision 5 amendments and decisions (2026-12-18)

Revision 5 checks revision 4 against the implemented workflow and scripts
(`.github/workflows/res-build-native.yml`,
`tools/res/graphics/build-llvm-family-native.py`,
`tools/res/graphics/check-asset-hygiene.py`,
`tools/res/publish_draft_release.py`) and the repository rules (`AGENTS.md`).
Where §8 and an earlier section differ, §8 wins. D9–D13 are decided; each
states the finding it answers, the decision, and why.

### 8.0 Text corrections (no decision change)

- §0.7, §0.8, §0.11, §1.1, §3.1 (steps 1–2), §5.1 gate 10: removed the claims
  that the `mcpp` engine fix is delivered by this work ("fixed, with tests, in
  `mcpp` before ...", "`mcpp` engine fix PR", `platforms += "windows"`). They
  contradicted the confirmed decision: `mcpp` is issue-only (#1100),
  `windows-msvc-abi` is default off, and `platforms` does not gain `windows`
  until the upstream fix is released and the feature verified.
- §0.3, D1, §1.3: "in the same build" corrected; the two Windows shapes are
  different CMake configurations (D9).
- D2, §3: the packaging script is `build-llvm-family-native.py`.
- Appendix B: marked as a sketch; the implemented workflow is authoritative.

### 8.1 D9 — Windows shapes are two independent legs, with a dry run first

Finding. The shared shape (`LLVM_BUILD_LLVM_DYLIB(_VIS)`,
`LLVM_LINK_LLVM_DYLIB`, `CLANG_LINK_CLANG_DYLIB`) and the static shape
(`LLVM_BUILD_LLVM_C_DYLIB`) are different configurations; they cannot come out
of one build. The first implementation tried shared, and on any failure deleted
the build tree and rebuilt static inside the same 360-minute hosted job. A
shared attempt failing late (linking `LLVM.dll` / `clang-cpp.dll`) can consume
most of the budget, leaving no time for the fallback and so no shape at all.
The shared configuration also requests no `LLVM-C.dll`, while the Windows text
assumed one in both shapes; it sets `LLVM_EXPORT_SYMBOLS_FOR_PLUGINS` together
with `LLVM_LINK_LLVM_DYLIB`, a combination not verified against the 23.1.3
CMake with clang-cl; and the failed attempt's logs were never uploaded.

Decision.

- The packaging script takes `--shape shared|static` (Windows only; macOS is
  always shared). The workflow's matrix has two independent Windows legs
  (`windows-x86_64` × `shape`), each with its own timeout, result and artifacts.
  No in-job fallback.
- Draft asset names carry the shape for review only
  (`llvm-dev-23.1.3-windows-x86_64-<shape>.zip`); after review the chosen shape
  is published under the unsuffixed final name. The shape actually published is
  recorded in provenance and in `.agents/docs/llvm-dev.md`.
- Before any full build, a configure-only plus reduced-target (X86 only) dry run
  of both shapes settles the plugin-export combination and the `LLVM-C.dll`
  question, and measures wall time, disk and RAM on `windows-2022` and
  `macos-15`. It is the first deliverable after the workflow PR merges.
- Logs from every leg (scrubbed with the same needles as the payload) are
  uploaded with `if: always()`, so a failed multi-hour build is diagnosable.

Why. Independent legs make failure bounded and visible: one shape failing does
not consume the other's budget, the two legs run in parallel (no longer than the
slowest one), and the reviewer gets evidence for both shapes instead of a
silent fallback. The dry run costs minutes and prevents spending hours on a
configuration that cannot configure. The alternative (sequential fallback,
time-boxed) keeps the same total build time in the worst case and still can
leave no shape; it only saves runner minutes when the shared shape succeeds,
which is not worth losing the guarantee.

### 8.2 D10 — Windows `libllvm` only when the shared shape passes

Finding. With only the static shape, the first implementation packed
`libllvm` Windows as a copy of `bin/LLVM-C.dll`. That DLL is already inside the
kit, and a package named `libllvm` implies the C++ runtime that `libLLVM.so` is
on Linux.

Decision. `xim:libllvm@23.1.3` for Windows exists only if the shared shape
passes (`LLVM.dll`, plus `LLVM-C.dll` if present). Otherwise it has no recipe
entry and is recorded as not applicable, with the reason, in §1.1, Appendix A,
D7 and the package note. The script does not pack a `libllvm` Windows archive
for the static shape.

Why. A package must contain what its name promises. Shipping the C API DLL as
`libllvm` would let a consumer believe the C++ API is available as a shared
runtime and fail at link or load time, and would add a second copy of a file
the kit already carries. The completeness target is "every artifact exists and
works, or is explicitly not applicable with the reason", which this satisfies
without an unfaithful asset.

### 8.3 D11 — VC runtime: never bundle, declare `xim:vcruntime`

Finding. D8 and gate 3 left the runtime closure open (kit `deps`, payload
redistribution, or toolchain deployment). The repository already answers it:
`xim:vcruntime` (`pkgs/v/vcruntime.lua`, app-local deployment) exists, and
`tests/test_no_compiler_runtime_in_payloads.py` forbids bundling runtime DLLs in
payloads. The hygiene scanner's allowlist accepts `vcruntime140.dll`,
`msvcp140.dll` and siblings unconditionally, so a payload with an undeclared
runtime dependency would pass.

Decision.

- No runtime DLL is ever placed in a payload.
- `xim:libllvm` Windows declares `deps.runtime = { "xim:vcruntime" }`.
- `xim:llvm-dev` remains a build-only kit. Its consumers (mcpp, default
  `x86_64-windows-msvc`) already build `/MD` against the same toolset; the
  kit's own tools (`clang.exe`, `llvm-config.exe`) are exercised by a verify
  test on a host that has the MSVC toolset or `xim:vcruntime`.
- The hygiene scanner's VC-runtime allowance is tied to a declaration: a test
  fails if an asset imports a VC runtime DLL while its recipe declares neither
  `xim:vcruntime` nor the documented MSVC-toolset coupling.
- To confirm during implementation: how `place-dlls` supplies
  `VCRUNTIME140.dll` to a consumer program that links `LLVM.dll`.

Why. It follows the repository rule that what a payload loads is declared as an
`xim:` dependency or placed by the xpkg, never taken from the machine, and it
reuses an existing package instead of inventing a redistribution path that a
repo test already forbids. Tying the scanner to the declaration makes the D8
closure claim true rather than a passing allowlist.

### 8.4 D12 — The token job runs only from `main`

Finding. `workflow_dispatch` can be started on any branch by anyone with write
access. The `review-draft` job checks out that ref and runs
`.github/actions/*` and `tools/res/publish_draft_release.py` with
`XLINGS_RES_TOKEN`; without a restriction, modified code on a branch runs with
the write token. The earlier text said "main-triggered only" without a mechanism.

Decision.

- The `xlings-res-publish` environment's deployment branches are restricted to
  `main` (a repository setting, verified before the first dispatch, not a file
  in the pull request).
- `review-draft` also carries `if: github.ref == 'refs/heads/main'`, so it is
  skipped, not failed, on any other ref.
- The secretless `build` jobs may run on a branch, which is how the workflow is
  exercised before merge; their artifacts reach the token job only from `main`.

Why. Two independent controls: the environment rule protects the secret even if
the file is edited, and the `if:` makes the intent visible in the workflow and
stops a branch run from queuing for approval. Keeping build jobs open to
branches preserves pre-merge testing at no secret exposure.

### 8.5 D13 — Consumer probes use the packaged toolchain

Finding. The kit is built by the bootstrap compiler (Apple Clang with the
Xcode SDK libc++ on macOS; clang-cl with the MSVC STL on Windows), but mcpp
consumers compile with the packaged `llvm@23.1.3`, which on macOS uses its own
libc++ headers. A kit whose public C++ API (`std::string`, `std::vector`, ...)
was compiled against Apple's libc++ headers can differ in ABI-affecting
configuration from a consumer using LLVM 23's libc++ headers; a probe built by
the bootstrap compiler cannot show it.

Decision. At least one native consumer probe per platform is compiled and
linked by the **packaged** `xim:llvm@23.1.3` (installed by the workflow before
the build; the script takes its `clang++` as `--consumer-cxx`): `llvm-config
--cxxflags/--libs` plus a program that builds an IR module and, for the shared
shape, also calls `clang::getClangFullVersion()` so that `libLLVM` and
`clang-cpp` are loaded together at run time. The Clang plugin load stays an
acceptance item of the mcpp-index `llvm-libclang` member (D4), where the plugin
is built the way a consumer builds it. This amends D1/D8 and gates 1, 2 and 8.

Why. The contract the kit must meet is "works for the toolchain consumers use",
not "works for the toolchain that built it". The probe is the only place the
mismatch between the two surfaces before publication, when it is still a free
fix.

### 8.6 Other findings recorded

- **Runner capacity and diagnostics.** A hosted macOS arm64 runner has few
  cores and little RAM; `libLLVM` and `libclang-cpp` links with
  `LLVM_PARALLEL_LINK_JOBS=1` may exceed time or memory. The D9 dry run
  measures this before the full legs. The script removes its work tree only on
  success; with D9's log upload (`--log-out`, artifact `logs-*`) a failure
  leaves evidence. If hosted runners
  cannot finish, the D2 runner-capacity gate applies; no parity is claimed
  without the probes.
- **Draft release visibility (to verify).** `release get --latest` ignoring
  drafts is the only property checked so far. Tooling that lists releases with a
  write token (`tools/res/publish.py`, the updater's resource resolution, the
  `mirror-failed` tracking) can see drafts: confirm none treats a `review-*`
  draft as a published tag or asset source, and that deleting the draft leaves
  no `review-*` git tag (GitHub creates the tag only on publish).

### 8.7 Confirmed unchanged

- Per-platform shape (macOS shared + RTTI; Windows static as the industry norm,
  shared as an attempt) and the survey behind it.
- Review-only draft release with a `review-*` tag distinct from the final tag,
  add-only upload with digest read-back, no `publish.py` change, GitCode only
  by local `gitany` from reviewed bytes.
- `llvm.libcxx` Windows behind `windows-msvc-abi`, default off, `23.1.3`
  immutable, `mcpp` issue-only.
- D8 hygiene gate as a hard block before draft upload; the scanner reports
  offsets without echoing matched text.
- The PR order of §3.1, with the upstream `mcpp` fix as an external dependency.

### 8.8 Resulting implementation changes (IP-1 amendment, before merge; done)

| Change | Where | Decision |
|---|---|---|
| `--shape shared\|static`, no in-job fallback, no static `libllvm` Windows archive | `tools/res/graphics/build-llvm-family-native.py` and its test | D9, D10 |
| Windows shape matrix legs, shape-suffixed review names, `if: always()` log upload | `.github/workflows/res-build-native.yml`, `tools/res/publish_draft_release.py` | D9 |
| `if: github.ref == 'refs/heads/main'` on `review-draft`; environment branch rule | workflow + repository setting | D12 |
| VC-runtime allowance tied to a recipe declaration | `tools/res/graphics/check-asset-hygiene.py` and its test | D11 |
| Consumer probe compiled by the packaged `xim:llvm@23.1.3` | workflow step + `--consumer-cxx` | D13 |
| Dry-run mode (configure-only, X86-only) | script and workflow input | D9 |

### 8.9 Findings of the first native dry runs

The D9 dry run (configure plus the shape's link targets, hosted runners) exposed
host-specific defects that no Linux test can show. Each is fixed in the script
with a test; they are recorded because they change the build contract.

| Finding | Evidence | Resolution |
|---|---|---|
| GNU tar on Windows reads `D:\work\x.tar` as `host:path` | `Cannot connect to D: resolve failed` while extracting the source | the source is extracted with Python's `tarfile` on every host (digest-checked first; links a host refuses to create are skipped and counted; members outside the target are rejected) |
| `LLVM_LINK_LLVM_DYLIB` is rejected together with `LLVM_EXPORT_SYMBOLS_FOR_PLUGINS` | CMake error at `HandleLLVMOptions.cmake:1500` (LLVM 23.1.3) | the shared shape does not set the export flag; a plugin links the shared DLL |
| MSVC environment not applied; `ml64` missing | CMake "Found assembler: ml64" with an unknown identification, then the BLAKE3 `.asm` step failed | `vcvars64.bat` is read back through a batch file (not `cmd /c "call ..."`), and the run fails early when `ml64` is not on `PATH` |
| `LLVM_ENABLE_PLUGINS=ON` makes `LLVM_ABI` a `dllimport` annotation (`CMakeLists.txt:1133-1137`); only a DLL build defines `LLVM_EXPORTS` | `FileCheck.cpp: definition of dllimport static field not allowed` in the static shape | the **static Windows shape has plugins off**, as the upstream archive and vcpkg; plugin support belongs to the shared shape only. D1/D3/D4 text that says "plugins on" for the static shape is superseded |
| The first `clang` on a hosted macOS image's `PATH` is Homebrew LLVM, not Apple Clang | `ld64.lld: undefined symbol std::__1::__hash_memory` (a newer libc++ header against the system dylib) | the bootstrap compiler is `xcrun --find clang`, checked to be Apple Clang; this is the same header/dylib mismatch D13 guards against on the consumer side |
| The first `build()` shadowed the `platform` module with its argument; an empty array under `set -u` fails in bash 3.2 | found in review before any native run | fixed with tests |

Consequences for the plan: (a) the static Windows kit cannot load Clang
plugins, so the `llvm-libclang` plugin acceptance (D4) applies to the shared
shape only and is recorded as a documented reduction for the static shape;
(b) native defects are found per run, so every change to the script is exercised
by a branch dry run (`workflow_dispatch` on the branch: the build jobs hold no
secret and `review-draft` is skipped for any non-`main` ref) before it merges.

### 8.10 Outcome of the shared Windows shape: no-go on 23.1.3

The shared clang-cl superset configured (after dropping the plugin-export flag)
and compiled more than two thousand steps, then failed in LLVM's own headers:

```text
llvm/lib/Transforms/Vectorize/VPlan.h(3851,3): error: attribute 'dllexport'
cannot be applied to member of 'dllexport' class      (LLVM_ABI expands to dllexport)
```

`LLVM_BUILD_LLVM_DYLIB_VIS` is the test-oriented option the survey already
flagged (§1.3); with 23.1.3 sources and clang-cl it does not build, and clang
reports this as a hard error, not a warning. Fixing it would mean patching LLVM
sources, which the kit does not do (the payload is upstream-pure
`llvmorg-23.1.3`).

Decision (the go/no-go that D9 reserved):

- **The Windows kit is the static shape** (RTTI on, `X86;AMDGPU;SPIRV`,
  `LLVM*.lib` + clang `.lib`s, `LLVM-C.dll`/`libclang.dll`, plugins off per 8.9).
  It is the industry-standard shape (§1.3) and the one the recipes and bindings
  assert.
- **Windows `xim:libllvm@23.1.3` is not published** (D10): there is no shared
  `LLVM.dll` to be the runtime of. It is recorded as N/A, not as a gap.
- `llvm.dev` / `llvm.libclang` Windows consume the static kit: the link
  interface comes from `llvm-config --libs --system-libs` and the CMake
  components (D4's static-baseline branch is the Windows contract). Clang plugin
  loading is not offered on Windows; the plugin acceptance of the `llvm-libclang`
  member is gated to Linux/macOS with the reduction stated in the skill and docs.
- The `shared` leg stays in the workflow as an explicit opt-in
  (`windows-x86_64-shared`) so the option can be retried against a later LLVM; the
  default `windows-x86_64` is the static leg only.
- D3's Windows branch for `llvm-dev` asserts the static file set only;
  `required_kit_files` keeps the shared set for the opt-in leg.

### 8.11 Outcome of the first complete native runs (2026-12-18)

Both kits build, probe, scan and pack on the hosted runners, and the review draft
is filled from `main` by the review-draft job.

| Leg | Dry run (X86 only, link targets) | Full run | Archive (compressed) |
|---|---|---|---|
| macOS arm64, shared | 3 cores, 55 min, ~1.2 GiB disk | ~50 min | kit 167 MiB, `libllvm` 29 MiB |
| Windows x86_64, static | 4 cores, 21 min, ~1.2 GiB disk | ~60 min | kit 974 MiB (no `libllvm`, D10) |
| Windows x86_64, shared | no-go on 23.1.3 (8.10) | not run | none |

Review facts, read from the draft's archives (digests equal the sidecars and the
API read-back; each archive's top directory is `llvm-dev-23.1.3` or
`libllvm-23.1.3`):

- macOS: arm64 only; `LC_BUILD_VERSION` minos 14.0; install names `@rpath/...`;
  `LC_RPATH` `@loader_path/../lib`; load commands only `/usr/lib`, `/System` and
  the kit's own `@rpath` libraries; `LLVMConfig.cmake` says RTTI on, plugins on,
  targets `X86;AMDGPU;SPIRV`, `LLVM_LINK_LLVM_DYLIB ON`; the contract files of D3
  are present.
- Windows: the contract files of D3 (static shape) are present; PE imports are
  Windows system DLLs, the UCRT api-sets and the dynamic VC runtime
  (`MSVCP140`, `VCRUNTIME140`, `VCRUNTIME140_1`), nothing else (D11);
  `LLVMConfig.cmake` says RTTI on, plugins off (8.9), targets as above.
- Build-machine traces: none. The only matches of a search for runner, work and
  home paths are upstream constants (an example `/Users/foo/...` in a help text, a
  system path-prefix table, Clang's list of historical Visual Studio include
  directories, a `C:\Users\Default` comment).

Defects found on the way, besides 8.9: a draft's tag is rewritten by GitHub to
`untagged-<hash>`, so the review draft is found by its **name** and every later
`asset` call carries the draft's real tag (a lookup by the review tag created a
new draft on every run); and the CI gitany pin moved to 2026.12.6.2, which
reads a draft by its id.

Open item O6 (size of the Windows kit). Of its 3375 MiB uncompressed, 2528 MiB
are 109 statically linked executables (each Clang variant is ~116 MiB), against
~520 MiB of `.lib` files and ~250 MiB of DLLs. The contract needs four tools
(`llvm-config`, `llvm-tblgen`, `clang`, `clang++`); the rest is also what
`xim:llvm-tools` ships. Deleting executables after the install is not an option:
`LLVMExports*.cmake` names every exported tool and `find_package(LLVM)` would
fail on the missing files. Installing only the needed components
(`LLVM_DISTRIBUTION_COMPONENTS`, the install tree then lists exactly what is
there) would bring the kit to roughly a third. The asset works as it is (974 MiB,
under the 2 GiB release limit); trimming is a size decision, taken before or
after the first publication, and a published asset is never replaced (a trimmed
kit would be a new asset name or revision).

O6 decision: the static Windows kit is trimmed **before** its first publication.
It is configured with `LLVM_DISTRIBUTION_COMPONENTS` (`llvm-headers`,
`llvm-libraries`, `cmake-exports`, `llvm-config`, `llvm-tblgen`, `LLVM-C`,
`clang-headers`, `clang-libraries`, `clang-cmake-exports`,
`clang-resource-headers`, `clang`, `libclang`, `libclang-headers`), builds the
`distribution` target (the other tools are not even compiled) and runs
`install-distribution`. `llvm-readobj`, which the hygiene gate reads PE imports
with, is built and run from the build tree and is not installed. Checked on a
Linux configure of the same source with the same components: the installed
`LLVMExports.cmake` lists exactly `llvm-tblgen` and `llvm-config`, and
`ClangTargets.cmake` lists exactly `clang`, so `find_package` stays consistent.
macOS keeps its full install (the published asset is 167 MiB and does not change).
The Windows names `LLVM-C` and `libclang` are validated by the next Windows
configure; the contract check (`required_kit_files`) fails the run if the
install lacks a file a consumer needs.

### 8.12 Outcome: what is published and merged (2026-12-18)

- **Published** (`xlings-res/llvm-dev` and `xlings-res/libllvm`, tag `23.1.3`, GitHub and
  GitCode, read back byte for byte): `llvm-dev-23.1.3-macosx-arm64.tar.gz` (167 MiB),
  `libllvm-23.1.3-macosx-arm64.tar.gz` (29 MiB), `llvm-dev-23.1.3-windows-x86_64-static.zip`
  (369 MiB; 1316 MiB installed, from 3375 MiB after O6). Linux assets were not touched. The
  review draft was deleted after publication; no `review-*` tag remains.
- **Recipes** (merged): `xim:llvm-dev` macOS and Windows, `xim:libllvm` macOS (xim-pkgindex
  #2155, #2158); no Windows `libllvm` (D10, §8.10). The Windows kit declares
  `deps.runtime = { "xim:vcruntime" }` and the hook places the DLLs app-local (D11).
- **Tooling found on the way**: the updater's `verify_candidates` crashed when a change added
  a platform to an existing package (xpkgindex-update#22, pin in #2157); the distribution trim
  of O6 (#2156).
- **mcpp-index**: the macOS bindings of `llvm.dev` and `llvm.libclang` are merged (mcpp-index
  #1070). Their macOS legs are red and listed in `tests/known-red.tsv` under mcpp-index#1072:
  the pinned mcpp 2026.12.13.2 bundles xlings 2026.12.5.3, which cannot see the xim index since
  its floor moved to xlings 2026.12.18.1 (mcpp-community/mcpp#1102 tracks the bump). The
  `candidate llvm:libclang` Linux checks fail for a reason unrelated to this change (a bare
  `mcpp test` does not build the member's plugin target; mcpp-index#1073).
- **Not done at the time, blocked outside this repository**: the Windows bindings of
  `llvm.dev` and `llvm.libclang` and `llvm.libcxx` 23.1.3.1 on Windows. Their CI legs would hit
  the same xlings floor as the macOS ones, and the libc++ Windows work needed the mcpp engine
  fix filed as mcpp#1100. A binding that nothing can run would be a claim without a check, so it
  waited for an mcpp release. That release is recorded in §8.13.

### 8.13 The mcpp release that was waited for, and what running against it found (2026-12-20)

mcpp v2026.12.20.1 and v2026.12.20.2 (published 2026-12-20; v2026.12.18.1 carried neither fix)
lift both blockers of §8.12, which the macOS bindings then confirmed by running:

| Blocker | State in v2026.12.20.2 | Evidence |
|---|---|---|
| Bundled xlings below the index floor (mcpp#1102) | **Lifted.** The linked libxlings is xlings 2026.12.20.x, above the floor 2026.12.18.1 of the xim index. | the macOS kit installs from the xim index in CI |
| PE graph-runtime flags on the MSVC ABI (mcpp#1100) | **Lifted in code** (`is_pe() && !is_msvc_env()`); not yet exercised, since no Windows binding exists. | `modules/toolchain-model/src/model.cppm` at the tag |
| Issues | #1100 and #1102 closed. | GitHub |

**macOS: verified.** mcpplibs/mcpp-index#1113 adds a job that installs mcpp 2026.12.20.2 with
`mcpp-community/setup-mcpp@v1` (1.0.2) and runs `llvm-dev`, `llvm-libclang` and
`llvm-libclang-cmake` on macos-15: all three pass. The workspace job skips them on macOS, the
three known-red rows are gone and mcpp-index#1072 is closed.

What running them found, which reading the release could not:

- **Two defects of the macOS bindings of §8.12 themselves**, never seen because the members
  were red before they linked: the `wanted` pattern needed a character between `libLLVM` (and
  `libclang-cpp`) and `.dylib`, so the unversioned names `-lLLVM` and `-lclang-cpp` find were
  not in the farm; and the farm check looked only at the versioned name. Fixed in the same pull
  request, with the unversioned name now checked.
- **The 23.1.3 macOS kit has an empty `LLVM_DEFAULT_TARGET_TRIPLE`** (`llvm/Config/llvm-config.h`;
  `LLVM_HOST_TRIPLE` is `arm64-apple-darwin24.6.0`). A tool that names no target, the kit's own
  clang included, sees `unknown target triple 'unknown'`. The libclang check now passes
  `--target=<LLVM_HOST_TRIPLE>`; the kit is unchanged, because a published asset is never
  replaced. Open item O7: set `-DLLVM_DEFAULT_TARGET_TRIPLE=<host>` in
  `build-llvm-family-native.py` and republish as a new revision, if the kit should work as a
  compiler driver without `--target`.
- **mcpp 2026.12.20.x is not a drop-in pin for the whole index.** A full sweep with every job on
  2026.12.20.2 (mcpplibs/mcpp-index#1110, closed) failed on Linux, macOS and Windows for reasons
  that have nothing to do with LLVM: a packed program's loader loses its execute bit and a
  Windows pack copy fails with ENOSYS (mcpp-community/mcpp#1113); on a glibc-2.43 runner the
  install hooks of `compat.libffi`, `compat.libdrm` and `compat.expat` report their files
  missing; `compat.openssl` calls `dep_install_dir("make")`, which the newer libxpkg refuses;
  and on the Linux llvm leg `llvm-libclang-cmake` stops at `mcpp.plugins ... install path
  missing after fetch`, which the old pin does not (probe run, mcpp-index#1112, closed) and a
  local run did not reproduce. So the pin of the workspace stays at 2026.12.13.2, and only the
  macOS kit consumers use the new release. The release also has no per-platform archive any more
  (openkal bundle, okb and `install.sh`), so any job that moves installs mcpp with setup-mcpp
  (which needed a fix of its own, mcpp-community/setup-mcpp#3: an mcpp that reuses xlings
  refuses `mcpp self config --mirror`, and the action took the refusal for a failure).

**Not done, and now for reasons of this repository's own work, not of a blocker:**

1. The Windows bindings of `llvm.dev` and `llvm.libclang` over the static kit, with
   `xim:vcruntime` declared (D11). They need a consumer contract for static libraries (no
   `-lLLVM`), a Windows leg of the `llvm-native` job, and a first real run.
2. `mcpplibs/libcxx` 23.1.3.1 and the Windows `llvm.libcxx` row. Gate 10 of §5.1 is open but not
   met: the claim needs a run of the graph libc++ on a Windows runner through target side,
   headers, std module, link, report and ABI tag.
3. Moving the rest of the index to a 2026.12.20.x mcpp, when the items above are fixed in mcpp.

Unchanged: no Windows `libllvm` (D10, §8.10), and mcpp-index#1073 (`candidate llvm:libclang` on
Linux) stays open.
