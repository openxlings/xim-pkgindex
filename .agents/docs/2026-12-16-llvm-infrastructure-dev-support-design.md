# LLVM infrastructure development support on mcpp (design)

Date: 2026-12-16
Status: proposed for review
Revision: 1 — namespace/org naming applied; split into `llvm.dev` + `llvm.libclang`;
`llvm.llvmdev` and `clang.dev` rejected; self-review added.
Scope: `mcpplibs/mcpp-index` (primary implementation), `openxlings/xim-pkgindex`
(bound kit contract, verification and documentation); no `mcpp` core engine change.

Related records:

- `.agents/docs/2026-12-16-llvm-2313-support-completeness-design.md` (23.1.3 toolchain,
  `llvm-dev`, `libllvm`, `libcxx-headers` and mcpp-index source packages)
- `.agents/docs/llvm-dev.md` (the xim development kit)
- `mcpp-index` packages `llvm.libcxx`, `llvm.compiler-rt-builtins`,
  `gcc.libstdcxx`, `compat.cudart`, `compat.sycl-runtime`

## 0. Core points

1. **Two new mcpp-index packages under the `llvm` namespace, both binding the same
   xim kit resource `xim:llvm-dev@23.1.3`:**
   - `llvm.dev@23.1.3` — LLVM core development kit (LLVM headers, `libLLVM`,
     `llvm-config`, `llvm-tblgen`, `LLVMConfig.cmake`).
   - `llvm.libclang@23.1.3` — Clang development kit (Clang C++ headers/tooling/
     plugins and `libclang-cpp`; plus the Clang C API `libclang` when the kit
     publishes it), depending on `llvm.dev@23.1.3`.
   - Runtime companion stays `xim:libllvm@23.1.3` for `libLLVM.so.23.1`.
   - Namespace follows upstream ownership: Clang belongs to the LLVM project, so
     it stays under `llvm`; `clang.dev` (new namespace) is rejected.
     `llvm.llvmdev` is rejected too: it repeats the namespace, breaks the
     `llvm.<component>` pattern of `llvm.libcxx` and `llvm.libclang`, and
     `llvm.dev` already maps to the industry `llvm-dev` / Nix `.dev` convention.

2. **Native mcpp is the primary path, and dependency granularity matters.**
   - An LLVM-only tool depends on `llvm.dev` and links `libLLVM` only; it does
     not acquire a `libclang-cpp` `DT_NEEDED`.
   - A Clang tooling/plugin/tool depends on `llvm.libclang`; it brings
     `llvm.dev` and links `libclang-cpp` (and `libLLVM` through `llvm.dev`).
   - Both packages enforce the same ABI gate: `requires = ["mcpp:c++-abi=libstdc++",
     "mcpp:c-abi=glibc"]`; a libc++ graph (`llvm.libcxx` or a libc++ toolchain
     without `gcc.libstdcxx`) is refused before compilation.
   - LLVM headers are classic textual C++ headers; native units use ordinary
     `.cpp` translation units or a module global fragment (`module; #include ...`),
     never `import llvm` or `import clang`.

3. **CMake is a strict exception lane, driven from `build.mcpp`.**
   - Used only when a project or vendored dependency already has a CMake build
     whose LLVM CMake targets/modules are its contract (`LLVMConfig.cmake`/
     `ClangConfig.cmake`, `add_llvm_pass_plugin`, `add_clang_plugin`,
     `tablegen(LLVM ...)`), or when TableGen/install logic genuinely needs them.
   - Mechanism: the existing `mcpp.plugins` build plugin feature `deps-cmake`
     (`mcpp.deps.cmake`), invoked from a root `build.mcpp`. `llvm.dev` supplies
     `LLVM_DIR`; `llvm.libclang` supplies `Clang_DIR`; the subproject is built
     and installed with the toolset mcpp resolved. Users still run
     `mcpp build` / `mcpp test`; there is no standalone CMake workflow.
   - No new build plugin and no mcpp core change.

4. **Complete delivery in this round, one PR per affected repository.**
   - `mcpp-index` single PR: both package descriptors + generated manifests/
     farms + package skill sheets + native and CMake acceptance members + docs
     (English/Chinese) + lint/test updates.
   - `xim-pkgindex` single PR: kit contract assertions used by both packages
     (including the `libclang.so` presence decision), cross-reference docs, and
     any asset/recipe correction the contract gate finds.
   - `mcpp` core: none planned. If a missing engine capability appears, it is
     handled in the owning repository per its rules, never worked around in
     `mcpp-index`.

5. **Scope in this round: Linux x86_64 and aarch64.**
   - Exactly the published `xim:llvm-dev@23.1.3` scope: Linux glibc x86_64/
     aarch64, targets `X86;AMDGPU;SPIRV`, shared `libLLVM`/`libclang-cpp`,
     RTTI on, GCC-built/libstdc++; `glibc >= 2.44`, `gcc-runtime >= 15`.
   - macOS/Windows kits, MLIR/lld/lldb development libraries, additional
     backends, building LLVM itself, and shipping `llvm-dev` binaries are
     outside this round (section 6).

## 1. Problem and boundaries

### 1.1 What exists and what it is not

| Artifact | Owner | What it is | Why it is not the infrastructure development path |
|---|---|---|---|
| `xim:llvm@23.1.3` | xim-pkgindex | compiler toolchain (clang/lld/binutils subset, compiler-rt, payload libc++ on Linux/macOS) | no LLVM/Clang development headers, CMake packages, `libLLVM` or `libclang-cpp` |
| `xim:llvm-dev@23.1.3` | xim-pkgindex | development kit: `include/llvm`, `include/clang`, `lib/libLLVM.so`, `lib/libclang-cpp.so`, `lib/cmake/{llvm,clang}`, `llvm-config`, `bin/clang`, other tools | one xim build-only package, no mcpp manifest, no per-component dependency interface, no ABI layer metadata; consumers must find its store path and pass flags by hand |
| `xim:libllvm@23.1.3` | xim-pkgindex | runtime-only `lib/libLLVM.so.23.1` | no headers, no CMake, no `libclang-cpp`; not a build input |
| `llvm.libcxx@23.1.3` | mcpp-index | libc++/libc++abi **source** package, std module, graph `c++-abi=libc++` | C++ standard library layer only; no LLVM/Clang development files; its ABI conflicts with the libstdc++-built kit |
| `llvm.compiler-rt-builtins@23.1.3` | mcpp-index | compiler-rt builtins source | compiler runtime layer for bare-metal/Apple/ok rows; not LLVM infrastructure |
| `libcxx-headers@23.1.3` | xim-pkgindex | header-only libc++ text package | standard library headers only |

### 1.2 What “LLVM infrastructure development” means here

1. **LLVM core infrastructure** (`llvm.dev`): LLVM IR, passes, JIT (Orc),
   backend/TableGen APIs, tools linking `libLLVM`.
2. **Clang development** (`llvm.libclang`): Clang AST/tooling/frontend C++ API
   and plugins linking `libclang-cpp`; Clang C API (`libclang`) when the kit
   publishes it; Clang tools/cmake package.
3. **CMake-owned LLVM infrastructure components** (exception lane): existing
   CMake projects using LLVM's exported targets/modules or TableGen macros.
4. **Development-stage execution**: `mcpp test` / `mcpp run` finds
   `libLLVM.so.23.1` / `libclang-cpp.so.23.1` from the declared packages.
5. **Shipping/deployment** of artifacts with those runtime libraries is
   separate: `xim:libllvm@23.1.3` covers `libLLVM`; a runtime package for
   `libclang-cpp` is not added in this round (section 6).

## 2. Decisions

### D1 — Package names, identity and version

| Package | Identity | Version | Role |
|---|---|---|---|
| `llvm.dev` | `namespace = "llvm"`, `name = "dev"` | `23.1.3` | LLVM core development kit binding |
| `llvm.libclang` | `namespace = "llvm"`, `name = "libclang"` | `23.1.3` | Clang development kit binding |

- Both versions equal the xim `llvm-dev` / LLVM release version. Packaging-only
  corrections move revision; a published version entry never changes.
- Namespace is the upstream project/organization: `llvm` for both LLVM and
  Clang components, as with existing `llvm.libcxx` and
  `llvm.compiler-rt-builtins`.
- Why `llvm.libclang`:
  - parallels `llvm.libcxx` (upstream library/component name) and Debian's
    `libclang-dev` convention;
  - a single Clang development package is the mcpp counterpart of xim's single
    kit; it depends on `llvm.dev` so Clang infrastructure users get LLVM
    headers/libs automatically;
  - its description/skill sheet explicitly states both Clang C++ API/tooling
    (`libclang-cpp`) and the Clang C API (`libclang`, when the kit publishes
    it), so the name is not read as C-API-only.
- Rejected names:
  - `clang.dev`: would create a `clang` namespace; Clang is part of the LLVM
    project, not an independent upstream organization;
  - `llvm.llvmdev`: repeats `llvm` across namespace and name, breaks the
    component naming pattern, and is not an industry spelling (`llvm-dev` ↔
    `llvm.dev`); the hyphenated `llvm.llvm-dev` is not better;
  - `llvm.libllvm`: easily confused with runtime-only `xim:libllvm`.
- Future split, only if a distinct C-API-only workflow or package-size concern
  appears: `llvm.libclang-cpp` could take C++ API/tooling and `llvm.libclang`
  stay C API, matching Debian's `libclang-dev` vs `libclang-cpp-dev`. Not done
  in v1; the `llvm.libclang` description states its current scope and the
  split would be a new package/version decision.
- No `autoupdate`: a new LLVM version requires the matching xim `llvm-dev`
  asset, its contract gate, and both mcpp packages in one coordinated change.

### D2 — Binding package shape, shared xim resource and generated content

Descriptors: `pkgs/l/llvm.dev.lua` and `pkgs/l/llvm.libclang.lua`, spec 1,
`type = "package"`, `mcpp = "mcpp.toml"` generated by `install()` (the
`gcc.libstdcxx` generated-manifest shape). Both declare the same xim kit as a
build-only dependency:

```lua
deps = { build = { "xim:llvm-dev@23.1.3" } },
```

Xlings installs one `xim:llvm-dev@23.1.3` payload in the store; both install
hooks read that payload and create their own small symlink farm. Nothing is
copied or re-downloaded. `xpkg_runtime_deps` reads the empty runtime side, so
`xim:llvm-dev` is not a runtime dependency of a shipped artifact.

Implementation gates for this shape:

- `pkginfo.build_dep("llvm-dev")` resolves on the pinned xlings/mcpp pair; the
  fallback store scan uses `$XLINGS_HOME/data/xpkgs` and the mcpp registry
  store, matching `compat.sycl-runtime`, never the host filesystem.
- `llvm.dev` and `llvm.libclang` installed together share the same xim
  payload; only one `xim-x-llvm-dev` store directory exists/needs installing.
- Neither package registers xim/xvm program shims. Tools are reached through
  the package farm paths via `mcpp::dep_dir(...)`, avoiding collision with
  `llvm`/`llvm-tools` shim ownership.

#### 2.1 `llvm.dev` farm and generated manifest

`install()`:

1. Locates the `xim:llvm-dev` payload; fails with an explicit error if absent.
2. Asserts the LLVM contract files:
   - `include/llvm/IR/Module.h`
   - `include/llvm-c/Core.h` (or the kit's C API header path)
   - `lib/libLLVM.so` and `lib/libLLVM.so.23.1`
   - `lib/cmake/llvm/LLVMConfig.cmake`
   - `bin/llvm-config`, `bin/llvm-tblgen`
3. Creates `<package>/mcpp_generated/llvm_dev/` symlinks only for LLVM core:
   - `include/llvm`, `include/llvm-c` from the kit's include directory;
   - `lib/libLLVM.so*`;
   - `lib/cmake/llvm`;
   - `bin/llvm-config`, `bin/llvm-tblgen`.
   - No `libclang-cpp`, no `include/clang`, no Clang tool, no libc/libstdc++/
     libgcc symlinks.
4. Writes `mcpp.toml`:

```toml
[package]
namespace = "llvm"
name      = "dev"
version   = "23.1.3"
description = "LLVM core development kit from xim:llvm-dev@23.1.3 as an mcpp dependency"
mcpp      = ">=2026.12.6.1"
requires  = ["mcpp:c++-abi=libstdc++", "mcpp:c-abi=glibc"]
agent_skill_doc = "docs/skill.md"

[build]
sources      = ["mcpp_generated/llvm_dev_anchor.c"]
targets      = { ["llvm_dev"] = { kind = "lib" } }
include_dirs = ["mcpp_generated/llvm_dev/include"]
ldflags      = ["-Lmcpp_generated/llvm_dev/lib", "-lLLVM"]

[runtime]
runtime_search_dirs = ["mcpp_generated/llvm_dev/lib"]
link_library_dirs   = ["mcpp_generated/llvm_dev/lib"]
```

(Exact keys, anchor target vs `sources = []`, and link order are validated
against the pinned mcpp and index lints; no new engine field is introduced.)

#### 2.2 `llvm.libclang` farm and generated manifest

`install()`:

1. Locates the same `xim:llvm-dev` payload; fails explicitly if absent.
2. Asserts the Clang contract files that the kit publishes:
   - `include/clang/Basic/Version.h` (C++ headers; `include/clang-c/Index.h`
     asserted when the C API is published);
   - `lib/libclang-cpp.so` and `lib/libclang-cpp.so.23.1`;
   - `lib/cmake/clang/ClangConfig.cmake`;
   - `bin/clang` and `bin/clang++`.
   - **C API gate**: if the kit ships `lib/libclang.so*` and `include/clang-c`,
     the farm exposes them and the C API is part of the package; if the kit
     lacks them, the xim-pkgindex PR either repairs the kit/assets within its
     rules or the package description/skill explicitly states that only the
     C++ API (`libclang-cpp`) is provided. This is decided by the asset audit,
     not assumed.
3. Creates `<package>/mcpp_generated/llvm_libclang/` symlinks only for Clang:
   - `include/clang` and `include/clang-c` (when present);
   - `lib/libclang-cpp.so*` and `lib/libclang.so*` (when present);
   - `lib/cmake/clang`;
   - `bin/clang`, `bin/clang++` (kit's own tools for plugin/tooling ABI
     consistency).
4. Writes `mcpp.toml` at the package root with a dependency on `llvm.dev`:

```toml
[package]
namespace = "llvm"
name      = "libclang"
version   = "23.1.3"
description = "Clang development kit (libclang-cpp C++ API, tooling/plugins; libclang C API when published) from xim:llvm-dev@23.1.3"
mcpp      = ">=2026.12.6.1"
requires  = ["mcpp:c++-abi=libstdc++", "mcpp:c-abi=glibc"]
agent_skill_doc = "docs/skill.md"

[dependencies]
llvm.dev = "23.1.3"

[build]
sources      = ["mcpp_generated/llvm_libclang_anchor.c"]
targets      = { ["llvm_libclang"] = { kind = "lib" } }
include_dirs = ["mcpp_generated/llvm_libclang/include"]
ldflags      = ["-Lmcpp_generated/llvm_libclang/lib", "-lclang-cpp"]

[runtime]
runtime_search_dirs = ["mcpp_generated/llvm_libclang/lib"]
link_library_dirs   = ["mcpp_generated/llvm_libclang/lib"]
```

- `llvm.libclang` depends on `llvm.dev`, so consumers get LLVM headers,
  `libLLVM` link flags and the LLVM runtime path transitively; the package's
  own `ldflags` adds `-lclang-cpp`. Link order/duplication with the dependency
  is verified by the acceptance member.
- For pure C API consumers (`clang-c`/`libclang.so`), the C API library is in
  the farm and the skill sheet documents adding `-lclang` on the project link
  line (or a future dedicated `llvm.libclang-cpp` split if C++ vs C separation
  becomes a real requirement). This is stated explicitly so the default
  `llvm.libclang` link does not silently promise C-API-only lean linking.
- `requires` is repeated on both packages for an explicit ABI error even if
  dependency ordering changes; the shared libstdc++/glibc contract is identical
  to `llvm.dev`.
- Each package's `install()` writes its own `docs/skill.md` (the package's
  `agent_skill_doc`, within the 100–300 line policy) and its descriptor/generated
  manifest carries an explicit description. No package includes the other's
  binaries or headers; only the shared xim payload is common.

### D3 — Native mcpp usage contracts

**LLVM core tool (`llvm.dev` only):**

```toml
[package]
name    = "my-llvm-tool"
version = "0.1.0"

[toolchain]
linux = "gcc@16.2.0"       # libstdc++; or llvm@23.1.3 + gcc.libstdcxx

[dependencies]
llvm.dev = "23.1.3"
```

```cpp
#include <llvm/IR/LLVMContext.h>
#include <llvm/IR/Module.h>
#include <llvm/IRReader/IRReader.h>
#include <llvm/Support/SourceMgr.h>
```

- Links `libLLVM` only; the acceptance test verifies the built binary's
  `DT_NEEDED` contains `libLLVM.so.23.1` and **not** `libclang-cpp.so.23.1`.
- Supplies include dirs, link flags, runtime search dirs and kit tools
  (`llvm-config`, `llvm-tblgen` via `mcpp::dep_dir("llvm.dev")`); no CMake,
  `LLVM_DIR`, `LD_LIBRARY_PATH`, or hand-written `-I`/`-L` paths.

**Clang tooling/plugin (`llvm.libclang`):**

```toml
[dependencies]
llvm.libclang = "23.1.3"   # brings llvm.dev@23.1.3
```

```cpp
#include <clang/Basic/Version.h>
#include <clang/Tooling/Tooling.h>
#include <clang/AST/ASTContext.h>
```

- Links `libclang-cpp` (and `libLLVM` transitively); `DT_NEEDED` includes
  `libclang-cpp.so.23.1`.
- Clang plugins are built against this farm's headers/`libclang-cpp` with the
  kit's C++ ABI and loaded with the kit's own `bin/clang`/`bin/clang++` in the
  `llvm.libclang` farm via `mcpp::dep_dir("llvm.libclang")`; the plugin ABI is
  tied to the same kit build as `libclang-cpp`.
- Clang C API consumers use `clang-c` headers and `-lclang` when the kit
  publishes `libclang.so`; the skill sheet states the explicit flag and the
  asset-gated scope.

**Common rules:**

- GCC toolchain (`gcc@16.2.0` on both Linux arches) is the default template
  because it is natively libstdc++ and matches the kit ABI. Clang is supported
  with `llvm@23.1.3` plus `gcc.libstdcxx = "16.1.0.1"`; docs/tests verify this
  graph as well. A plain `llvm@23.1.3` graph (payload libc++) is rejected by
  both packages' `requires`.
- Do not add `-fno-rtti`; the kit is built with RTTI on. The package injects no
  language-standard flags; LLVM 23 headers are C++17-compatible and mcpp's
  normal standard choice applies.
- LLVM/Clang headers are not C++ modules: use normal `.cpp` units, or put
  `#include` in a module global fragment (`module; #include ...`), never
  `import llvm` / `import clang`.
- TableGen: a single generation step can be a native `mcpp::action` invoking the
  `llvm.dev` farm's `bin/llvm-tblgen`; larger CMake-owned TableGen wiring uses
  the exception lane (D4).
- Runtime deployment boundary: `llvm.dev`/`llvm.libclang` are development
  packages. `mcpp run`/`mcpp test` work from the installed kit farms; do not put
  `xim:llvm-dev` in a shipped runtime closure. `xim:libllvm@23.1.3` covers
  shipping a tool that links `libLLVM.so.23.1`; shipping `libclang-cpp`
  consumers has no runtime package in this round (section 6).

### D4 — CMake exception lane (minimal, from `build.mcpp`)

**Strong reasons accepted** (any one, recorded in project documentation):

1. An existing project/vendored dependency uses LLVM's CMake exported targets
   or modules as its build contract (`find_package(LLVM CONFIG)`,
   `find_package(Clang CONFIG)`, `add_llvm_pass_plugin`,
   `add_clang_plugin`/`add_clang_library`, `tablegen(LLVM ...)`) and rewriting
   upstream files into an mcpp manifest would fork or obscure that contract.
2. CMake-driven generation/install logic is required and cannot be expressed as
   a single mcpp action without duplicating CMake machinery.
3. A third-party CMake-only infrastructure library must be built as a subproject
   and linked into an otherwise native mcpp project.

**Not accepted:** using CMake merely to discover headers/libraries, build a
simple pass/JIT tool, scaffold a new project, or replace mcpp's source model.

**Mechanism:**

- Existing `mcpp.plugins` build-plugin feature `deps-cmake` (module
  `mcpp.deps.cmake`) as a `[build-dependencies.mcpp]` host-module in the root
  project's `build.mcpp`. No new plugin in mcpp-index or mcpp-plugins for v1;
  no mcpp core change.
- Root remains an mcpp project declaring `llvm.dev` and/or `llvm.libclang` with
  GCC/libstdc++ or clang+`gcc.libstdcxx`. `build.mcpp` gets each farm root from
  `mcpp::dep_dir(...)` and passes explicit CMake dirs:

```cpp
import std;
import mcpp;
import mcpp.deps.cmake;

int main() {
    const std::filesystem::path llvm_kit =
        std::filesystem::path(mcpp::dep_dir("llvm.dev")) / "mcpp_generated/llvm_dev";
    const std::filesystem::path clang_kit =
        std::filesystem::path(mcpp::dep_dir("llvm.libclang"))
        / "mcpp_generated/llvm_libclang";

    // Keep the CMake subproject on the mcpp-resolved GCC payload and ABI:
    // deps-cmake 0.29.0 leaves the Linux GCC row to CMake's own compiler
    // detection (the GCC payload needs mcpp's sysroot/binutils flags).
    const std::string cc = mcpp::tool("cc");
    const std::string cxx = mcpp::tool("cxx");
    const std::string ar = mcpp::tool("ar");
    const std::string ninja = mcpp::ninja_program();
    std::string toolchain_flags;
    if (const char* sysroot = mcpp::toolchain_sysroot(); sysroot && *sysroot)
        toolchain_flags += "--sysroot=" + std::string(sysroot) + " ";
    if (const char* binutils = mcpp::toolchain_binutils_dir(); binutils && *binutils)
        toolchain_flags += "-B" + std::string(binutils) + " ";

    mcpp::deps::cmake::options o;
    o.source      = "cmake";                 // the exceptional CMake subproject
    o.prefix_path = { llvm_kit.generic_string(), clang_kit.generic_string() };
    o.cache_args  = {
        "-G", "Ninja",
        "-DCMAKE_MAKE_PROGRAM=" + ninja,
        "-DCMAKE_C_COMPILER=" + cc,
        "-DCMAKE_CXX_COMPILER=" + cxx,
        "-DCMAKE_AR=" + ar,
        "-DCMAKE_C_FLAGS=" + toolchain_flags,
        "-DCMAKE_CXX_FLAGS=" + toolchain_flags,
        "-DLLVM_DIR=" + (llvm_kit / "lib/cmake/llvm").generic_string(),
        "-DClang_DIR=" + (clang_kit / "lib/cmake/clang").generic_string(),
    };
    o.libraries   = { "llvm_cmake_probe" };
    o.shared      = true;
    return mcpp::deps::cmake::use(o) ? 0 : 1;
}
```

- `deps-cmake` configures/builds/installs the CMake subproject with the toolset
  mcpp resolved (Ninja, same compiler/ABI as the root) and maps the prefix into
  the mcpp build. Explicit `LLVM_DIR`/`Clang_DIR` ensure CMake never falls back
  to a host LLVM. Measured on deps-cmake 0.29.0 (mcpp 2026.12.13.2): the Linux
  GCC row resolves as `detected`, so without explicit `cache_args` CMake can
  pick a host `c++` with a different C++ ABI (in a libc++-configured dev shell
  this produces `[abi:cxx11]` link failures). Passing `mcpp::tool(...)`,
  `mcpp::ninja_program()` and `mcpp::toolchain_sysroot()` /
  `mcpp::toolchain_binutils_dir()` through `cache_args` keeps the subproject on
  the root's GCC payload and Ninja without adding a private runner or plugin.
  The same run with `llvm@23.1.3` + `gcc.libstdcxx` shows the plugin names
  clang but does not pass the graph's `-stdlib=libstdc++` / include flags, so
  the CMake subproject builds with libc++ and fails to link against the root;
  tracked in mcpp-community/mcpp-plugins#79, while native
  clang+`gcc.libstdcxx` is verified.
- CMake configs under the symlink farms are tested for relocatability: if the
  installed config embeds an original store prefix that cannot resolve through
  the farm, a package-local generated redirect/cmake wrapper is added and tested
  (never an edit to the kit).
- Acceptance proves a CMake subproject with `find_package(LLVM 23.1 CONFIG
  REQUIRED)` and `find_package(Clang CONFIG REQUIRED)` builds and its installed
  library is linked/executed by a native mcpp test; `LLVM_PACKAGE_VERSION` =
  23.1.3 and expected targets are asserted.
- If `deps-cmake` exposes a defect (toolset/ABI forwarding, path handling), it
  is handled in its owning repository per repository rules, not replaced by a
  private CMake runner in mcpp-index.

### D5 — ABI, version and platform consistency

- **Version lock**: `llvm.dev@23.1.3` and `llvm.libclang@23.1.3` ↔
  `xim:llvm-dev@23.1.3`; runtime `xim:libllvm@23.1.3`.
  `libLLVM.so.23.1`/`@LLVM_23.1` and `libclang-cpp.so.23.1` are one
  major.minor unit. No 23.1.6 binding because xim publishes no 23.1.6 kit.
- **Compiler/stdlib ABI**: kit is GCC-built (x86_64 GCC 15.1.0, aarch64 GCC
  16.2.0), RTTI on, linking libstdc++; both packages require
  `mcpp:c++-abi=libstdc++` and `mcpp:c-abi=glibc`. GCC toolchain works
  directly; clang toolchain must carry `gcc.libstdcxx`. `llvm.libcxx` (libc++)
  is rejected for the kit's C++ API before compilation.
- **Platform/backends**: Linux x86_64/aarch64, glibc only, native host only;
  targets `X86;AMDGPU;SPIRV`; no macOS/Windows, no cross-target host-kit
  linking, no MLIR/lld/lldb development libs.
- **Runtime floors**: `glibc >= 2.44`, `gcc-runtime >= 15`; built tools are run
  and loader resolution recorded; `xim:llvm-dev` is absent from shipped runtime
  closures.
- **Shared-only flavour**: kit built with `LLVM_BUILD_LLVM_DYLIB=ON`,
  `LLVM_LINK_LLVM_DYLIB=ON`, `CLANG_LINK_CLANG_DYLIB=ON`; consumers link the
  shared `libLLVM`/`libclang-cpp` pair.

### D6 — User experience and agent semantics

```text
mcpp add llvm.dev@23.1.3          # LLVM core
mcpp add llvm.libclang@23.1.3     # Clang tooling/plugins (brings llvm.dev)
mcpp build                        # native; CMake subproject via build.mcpp only when justified
mcpp test / mcpp run              # runtime paths from the packages; no env vars
```

- **Discoverability**: both package identities and descriptions name the bound
  `xim:llvm-dev@23.1.3`; keywords/descriptions make `llvm.dev` vs
  `llvm.libclang` clear. xim `llvm-dev` documentation links back to both.
- **Agent-readable contract**: each generated package carries
  `agent_skill_doc = "docs/skill.md"`; `mcpp info llvm.dev --agent-skill-doc`
  and `mcpp info llvm.libclang --agent-skill-doc` print their own decision
  sheets:
  - compiler -> `xim:llvm`; editor tools -> `xim:llvm-tools`;
  - LLVM IR/Pass/JIT/backends -> `llvm.dev`;
  - Clang AST/tooling/plugins/C API -> `llvm.libclang` (brings `llvm.dev`);
  - runtime `libLLVM` -> `xim:libllvm@23.1.3`;
  - libc++ source/#2116 -> `llvm.libcxx`; libstdc++ under clang -> `gcc.libstdcxx`;
  - CMake strong-reason lane only via `mcpp.plugins` `deps-cmake` in `build.mcpp`.
- **No hidden environment**: no `LLVM_DIR`, `PATH`, `LD_LIBRARY_PATH`, or
  `XLINGS_HOME` edits for native use; build programs use
  `mcpp::dep_dir("llvm.dev")` / `mcpp::dep_dir("llvm.libclang")` for kit tools.
- **Actionable failures**:
  - libc++ graph: mcpp layer check names both `libc++`/`libstdc++` and remedy
    (`gcc.libstdcxx` or GCC toolchain);
  - absent kit: install hook names `xim:llvm-dev@23.1.3`;
  - unsupported platform: no xpm/platform declaration on macOS/Windows; docs
    state kit gap; no host fallback;
  - missing contract file: install hook names it.
- **Privacy/path hygiene**: apply §9.8 of
  `.agents/docs/2026-12-16-llvm-2313-support-completeness-design.md`: no local
  absolute paths, usernames, hostnames, e-mail addresses or tokens in
  descriptors, generated files, docs, skill sheets, tests or PR text.
- **No core schema invention**: existing mcpp fields only (`requires`,
  `include_dirs`, `ldflags`, `runtime_search_dirs`, `agent_skill_doc`,
  `deps-cmake`).

## 3. Acceptance and verification

All workspace members are Linux-gated; non-Linux platforms compile a no-op main
(and, for `llvm-libclang`, a placeholder static plugin library) so the
workspace matrix stays green, matching existing Linux-only members.

1. **`tests/examples/llvm-dev/` — LLVM core native acceptance**
   - `[indices] llvm = { path = "../../.." }`; `llvm.dev = "23.1.3"` under
     `cfg(linux)`; GCC toolchain `gcc@16.2.0` (libstdc++). A clang +
     `gcc.libstdcxx` variant is verified and recorded (second member or helper
     test home per repository conventions).
   - `tests/llvm_api.cpp`: parse IR, build/verify module, inspect function/
     instruction, print IR; assert `LLVM_VERSION_MAJOR == 23`,
     `LLVM_VERSION_MINOR == 1`.
   - Assert built binary `DT_NEEDED` has `libLLVM.so.23.1` and **not**
     `libclang-cpp.so.23.1` (via build.mcpp check action or an acceptance
     command in the member verification).
2. **`tests/examples/llvm-libclang/` — Clang native acceptance**
   - `[indices] llvm = { path = "../../.." }`; `llvm.libclang = "23.1.3"`
     under `cfg(linux)`; uses GCC toolchain; asserts `llvm.dev` is brought in
     transitively (LLVM header/lib use succeeds).
   - `tests/clang_api.cpp`: Clang tooling `buildASTFromCode`/AST inspection;
     asserts `CLANG_VERSION_MAJOR == 23`, `CLANG_VERSION_MINOR == 1`.
   - `tests/plugin/` + Clang plugin smoke: build a small Clang plugin target
     with mcpp that registers a pragma handler; the acceptance test invokes
     the kit's own clang with `-Xclang -load -Xclang <plugin>` and
     `-Werror=unknown-pragmas` on a source containing the pragma; missing
     plugin or ABI mismatch fails. (Measured: `mcpp test` invokes ninja with
     explicit goals, so a non-blocking `role = check` action in `build.mcpp`
     is not in that goal set; the test program performs the load check so it
     runs in CI `mcpp test` as well as `mcpp build`.) Never a host CMake
     fallback.
   - Assert `DT_NEEDED` includes `libclang-cpp.so.23.1` (and `libLLVM.so.23.1`
     via dependency). Verify `requires` rejects a libc++ graph on a throwaway
     manifest (`llvm@23.1.3` without `gcc.libstdcxx`) before compiling; record
     the diagnostic.
   - C API check when the kit publishes `libclang.so`: include `clang-c/Index.h`
     and link `-lclang` in a small project/test; otherwise the skill/doc records
     C API absence from the kit and the xim asset gate decides the repair/scope.
3. **`tests/examples/llvm-libclang-cmake/` — CMake exception lane**
   - `cmake/CMakeLists.txt`: `find_package(LLVM 23.1 CONFIG REQUIRED)`,
     `find_package(Clang CONFIG REQUIRED)`, builds a small library/executable
     using LLVM/Clang headers and exported targets; installs headers/library.
   - root `mcpp.toml` declares `llvm.dev` and `llvm.libclang` (both or via
     dependency) and the `mcpp.plugins` `deps-cmake` build dependency; `build.mcpp`
     calls `mcpp.deps.cmake::use` with `LLVM_DIR` from `llvm.dev` farm and
     `Clang_DIR` from `llvm.libclang` farm, using GCC toolchain.
   - native test includes the CMake-installed header and links/runs the
     installed library; asserts version/output; CMake configure must not find
     host LLVM.
4. **Contract/lint/lifecycle checks**
   - descriptor lints for both files: `check_package_name.lua`,
     `check_mirror_urls.lua`, `check_xpm_form.lua`,
     `check_platform_version_parity.lua`, `check_duplicate_versions.lua`,
     workspace member lints;
   - generated manifests parse on pinned mcpp; isolated `XLINGS_HOME` installs;
     `mcpp info <pkg> --agent-skill-doc` prints each sheet; `mcpp search` shows
     descriptions; `mcpp build`/`test`/`run` pass;
   - `mcpp pack`/runtime closure: `xim:llvm-dev` absent from shipped runtime
     closure; test tool loads `libLLVM.so.23.1`/`libclang-cpp.so.23.1` from the
     declared farm paths; ELF scan: expected `DT_NEEDED`, no build-machine
     absolute RUNPATH, no host fallback;
   - privacy scan of descriptors, generated files, skill sheets, docs, tests.

### 3.1 xim-pkgindex verification (single PR)

- Extend `tests/l/test_llvm_dev.py` (or appropriate verify test) with the
  consumer contract files: LLVM/Clang headers, `libLLVM.so`,
  `libclang-cpp.so`, `LLVMConfig.cmake`, `ClangConfig.cmake`, `llvm-config`,
  `clang`, `clang++`, `llvm-tblgen`, resource headers, plus `libclang.so`
  presence check; `llvm-config --version/--targets-built/--has-rtti/--shared-mode`.
- Update `.agents/docs/llvm-dev.md` (and descriptor description/keywords
  cross-reference without touching published version entries) to document the
  two mcpp bindings, the ABI/Linux scope and runtime companion `libllvm`.
- If the asset audit finds a missing required file (notably `libclang.so`) or
  layout issue, handle it in the same xim-pkgindex PR under its asset/
  immutability rules (new revision/version and resource read-back as needed),
  not by silently changing published entries.

### 3.2 CI and limits

- mcpp-index CI covers Linux x86_64, macOS arm64, Windows x86_64; new members
  gate LLVM work to Linux and compile no-ops elsewhere. mcpp-index CI has no
  Linux aarch64 leg; aarch64 is covered by xim kit contract tests and, for the
  mcpp binding, recorded as not run in CI unless a native aarch64 host is
  available locally. Final report must state exactly what ran and what did not.
- No `.github/**` workflow changes by this design unless a maintainer asks.

## 4. Repository/PR plan (one PR per repo)

| Repository | PR contents | Core engine? |
|---|---|---|
| `mcpplibs/mcpp-index` (single PR) | `pkgs/l/llvm.dev.lua` + `pkgs/l/llvm.libclang.lua`; generated manifests/farms/skill sheets; `tests/examples/llvm-dev/`, `tests/examples/llvm-libclang/`, `tests/examples/llvm-libclang-cmake/`; root `mcpp.toml` member entries; `docs/llvm-dev.md`/`docs/zh/llvm-dev.md` (covering both packages); design/implementation notes | no |
| `openxlings/xim-pkgindex` (single PR) | `llvm-dev` contract assertions for both packages (including `libclang.so` gate); `.agents/docs/llvm-dev.md` cross-reference/contract; any contract-gate asset/recipe fix under xim rules | no |
| `mcpp-community/mcpp-plugins` | none planned; existing `deps-cmake` is used; a defect is its own issue/PR in that repository | — |
| `mcpp` core | none planned; missing capability is filed/fixed in owning repo, not worked around in index | — |

## 5. Other development scenarios and split boundary

| Scenario | Package/owner in this round | Split decision |
|---|---|---|
| LLVM IR/Pass/JIT/Backend/TableGen C/C++ API | `llvm.dev@23.1.3` | core LLVM package; LLVM C and C++ APIs share one `libLLVM` and headers; no split |
| Clang AST/tooling/frontend/plugins (`libclang-cpp`) | `llvm.libclang@23.1.3` | single Clang development package; depends on `llvm.dev` |
| Clang C API (`libclang`) | same `llvm.libclang` when kit publishes `libclang.so`; otherwise asset-gated | future optional `llvm.libclang-cpp` split if C API/C++ separation demands it |
| libc++/libc++abi source, std module, #2116 patch | existing `llvm.libcxx@23.1.3` | keep separate source package; not LLVM API; libc++ ABI |
| compiler-rt builtins source | existing `llvm.compiler-rt-builtins@23.1.3` | keep separate |
| compiler toolchain / editor tools | `xim:llvm@23.1.3` / `xim:llvm-tools@23.1.3` | xim tools, not mcpp-index libraries |
| MLIR development | none (kit does not build MLIR) | future `llvm.mlir` only if xim kit adds MLIR headers/libs/CMake |
| lld/lldb development libraries | none (tools/kit do not provide dev libs) | future `llvm.lld`/`llvm.lldb` only if kit adds them |
| OpenMP/offload development | none | future `llvm.openmp` only if kit adds headers/runtime |
| cross/bare-metal sanitizer runtimes | none | future compiler-rt runtime source package if needed |

Tools (`opt`, `llc`, `lldb`, `clang-tidy`, etc.) are executables and belong to
xim packages/toolchain surface, not to the mcpp-index dev-library split.

## 6. Non-goals and recorded gaps

- macOS arm64 and Windows x86_64 `llvm-dev` kits: xim-side future gap;
  `llvm.dev`/`llvm.libclang` do not declare those platforms.
- Additional LLVM targets (AArch64/ARM/RISC-V/WebAssembly/etc.), MLIR, lld,
  lldb, clang-tools-extra dev libraries, SPIRV-LLVM-Translator/libclc for
  23.1.3: not in the published kit; separate xim work.
- Building/modifying LLVM itself from source as an mcpp package: out of scope;
  LLVM remains a CMake/source-tree workflow.
- Shipping a tool with `libclang-cpp`: no separate runtime package this round;
  `xim:libllvm@23.1.3` covers `libLLVM.so.23.1` only. Tools that need a
  redistributable Clang library runtime require a future xim runtime decision.
- Upstream #2116: no index/payload workaround; `llvm.libcxx` remains the
  project-side source path and is not compatible with the kit's C++ ABI.
- Cross-compilation against the host kit: unsupported; kit is host-architecture
  only.
- C-API-only lean linking from `llvm.libclang` defaults to documenting
  `-lclang`; a dedicated split package is a future decision.

## 7. Multi-angle self-review

### 7.1 Naming and identity

- **Finding**: namespace must reflect upstream organization; Clang is part of
  the LLVM project. **Resolved**: both packages use namespace `llvm`; `clang.dev`
  rejected. **Finding**: `llvm.llvmdev` repeats the namespace and breaks the
  `llvm.<component>` pattern; `llvm.dev` maps to `llvm-dev` and Nix `.dev`.
  **Resolved**: keep `llvm.dev`. **Risk**: `llvm.libclang` could be read as
  C-API-only. **Mitigation**: description and per-package skill sheet state it
  covers C++ API/tooling (`libclang-cpp`) and the C API (`libclang`) when
  published; future split path documented. **Finding**: `llvm.libclang` depends
  on `llvm.dev`, so Clang users do not need two dependency entries.
  **Resolved** in D2/D3. Future vertical splits (`llvm.mlir`, `llvm.lld`,
  `llvm.lldb`, `llvm.openmp`, `llvm.compiler-rt-*`) are only for real xim
  components, avoiding empty packages.

### 7.2 Packaging, shared resource and lifecycle

- **Finding**: two mcpp packages reading one xim kit must not duplicate the
  payload or cause an ambiguous dependency. **Resolved**: both xpm descriptors
  use the same `build` dependency `xim:llvm-dev@23.1.3`, empty runtime list;
  each install hook farms only its subset; xlings installs the xim payload
  once. **Gate**: verify `xpkg_runtime_deps` excludes `llvm-dev`, `mcpp pack`
  closure excludes it, and both packages coexist on one isolated home.
- **Finding**: mcpp package `build.mcpp` cannot find xim payloads without a
  path interface. **Resolved**: install hook uses `pkginfo.build_dep` plus
  registry-store fallback; consumer build programs get farm roots via
  `mcpp::dep_dir("llvm.dev"/"llvm.libclang")`; no host path lookup.
- **Finding**: CMake configs through symlinked farms may not be relocatable.
  **Resolved**: explicit implementation gate and package-local redirect/
  wrapper fallback; no kit mutation outside xim PR.
- **Finding**: symlink farm targets are local store paths; privacy rule says no
  local paths in published assets/docs. **Resolved**: published descriptors/
  anchors contain no store paths; farm symlinks are runtime package content like
  existing `compat.cudart`; privacy scan covers committed/generated text.
- **Finding**: `libclang.so` presence in the published kit is unknown until
  asset audit. **Resolved**: explicit C API gate + xim-pkgindex PR asset repair/scope
  decision; do not claim C API blindly.

### 7.3 ABI, runtime and version

- **Finding**: `libLLVM`/`libclang-cpp` are built with GCC/libstdc++, while
  mcpp's Linux LLVM toolchain defaults to libc++ on aarch64; silent mixing would
  fail at link/ABI. **Resolved**: both packages `requires`
  `mcpp:c++-abi=libstdc++` and `mcpp:c-abi=glibc`; documented GCC and
  clang+gcc.libstdcxx paths; negative test. **Finding**: kit needs glibc 2.44/
  gcc-runtime 15, layer `requires` has no version floor. **Resolved**: version
  contract documented and acceptance-runs recorded; xim deps carry floors;
  loader failures are caught in tests. **Finding**: Clang plugin ABI depends on
  exact build, not just version. **Resolved**: plugin links the farm's
  `libclang-cpp` with the kit's C++ ABI; smoke test loads it with the kit's
  own clang. **Finding**: version
  pairing with `xim:libllvm`; no 23.1.6 binding. **Resolved**: exact 23.1.3 lock;
  `libLLVM.so.23.1`/`@LLVM_23.1` and `libclang-cpp.so.23.1` asserted.
  **Gap recorded**: shipping `libclang-cpp` has no runtime package.

### 7.4 Native vs CMake support

- **Finding**: `features` cannot carry `include_dirs`/`ldflags`, so a single
  package cannot make Clang libraries optional; forcing `libclang-cpp` into
  LLVM-only tools is wasteful. **Resolved**: package split `llvm.dev` vs
  `llvm.libclang`; `DT_NEEDED` separation test. **Finding**: `llvm.libclang`
  depends on `llvm.dev`, but link flag propagation/order must be verified.
  **Resolved**: acceptance checks `-lclang-cpp` + transitive `-lLLVM` and
  runtime paths. **Finding**: CMake must not become the default path.
  **Resolved**: strict strong-reason list; only existing `mcpp.plugins`
  `deps-cmake` called from `build.mcpp`; no new plugin/core; `LLVM_DIR`/
  `Clang_DIR` come from separate farms; defect ownership stated.
- **Finding**: `deps-cmake` toolset behavior under clang+gcc.libstdcxx is not
  proven. **Resolved**: CMake acceptance member uses GCC toolchain (libstdc++)
  with explicit tool/flag pinning (see D4); native clang+`gcc.libstdcxx` is
  verified; CMake with clang+`gcc.libstdcxx` was measured to link against the
  wrong C++ ABI (plugin does not forward the graph's stdlib flags), recorded
  for mcpp-plugins rather than worked around in mcpp-index. **Finding**:
  TableGen-only step shouldn't drag in CMake.
  **Resolved**: native `mcpp::action` with farm `llvm-tblgen` documented first.
- **Finding**: no new engine field is needed. **Resolved**: existing
  `requires`, `include_dirs`, `ldflags`, `runtime_search_dirs`,
  `agent_skill_doc`, `deps-cmake` suffice; if a gate fails, report in owning
  repo.

### 7.5 User/agent experience

- **Finding**: two packages can confuse which one to pick. **Resolved**:
  descriptions, per-package `agent_skill_doc`, and a decision table in both
  skill sheets; docs en/zh; `mcpp search`/`mcpp info` discoverability.
  **Finding**: C API `-lclang` is not default link flag; **Resolved**:
  documented explicitly and gated by asset presence; future split option.
  **Finding**: silent host fallback would defeat hermeticity. **Resolved**:
  package errors on missing kit/contract files, no `LLVM_DIR` env reliance;
  CMake gets explicit farm dirs.

### 7.6 Testing, CI and PR scope

- **Finding**: workspace CI has no Linux aarch64 leg; **Resolved**: honest
  acceptance matrix and final report; no workflow edits; xim aarch64 contract
  tests cover kit asset. **Finding**: a libc++ rejection is a negative test and
  cannot be a passing workspace member. **Resolved**: documented throwaway
  manifest verification, recorded manually/CI-local. **Finding**: negative
  `DT_NEEDED` check needs evidence. **Resolved**: `llvm-dev` member asserts no
  `libclang-cpp`; `llvm-libclang` asserts presence; `mcpp pack` closure check;
  implementation report includes readelf output. **Finding**: PR scope could
  drift. **Resolved**: one mcpp-index PR with both packages/tests/docs;
  one xim-pkgindex PR for contract/docs/asset gate; no `.github` or core
  changes; no published version entry mutation; no autoupdate.

## 8. Open implementation gates (must pass before claiming completion)

1. **Shared build-only xim dependency**: `pkginfo.build_dep("llvm-dev")`
   resolves for both packages, one xim payload installs, consumer runtime
   closure excludes `xim:llvm-dev`; verified with pinned xlings/mcpp and
   `mcpp pack`.
2. **Farm/CMake relocatability**: `find_package(LLVM CONFIG)` /
   `find_package(Clang CONFIG)` and `llvm-config` work through farm paths on
   both x86_64 and aarch64 assets; generated redirect/wrapper if needed.
3. **ABI rejection and valid toolchains**: libc++ graph refused before
   compilation; GCC and clang+gcc.libstdcxx build/run applicable acceptance
   members.
4. **Dependency separation**: LLVM-only binary has no `libclang-cpp` in
   `DT_NEEDED`; Clang binary has it and links/loads plugin with farm clang.
5. **C API / `libclang.so` asset gate**: kit publishes or lacks it; xim PR
   repairs or package scope/docs records the decision; no false claim.
6. **Manifest/agent keys**: exact generated keys, link flag propagation,
   runtime dirs, `agent_skill_doc`, and mcpp floor accepted by pinned client
   and lints.
7. **Privacy gate**: no local absolute paths, usernames, hostnames, e-mail
   addresses or tokens in descriptors, generated files, docs, skill sheets,
   tests or PR text; published bytes/READMEs scanned.

## Appendix A — Package/product matrix for this design

| Artifact | Package/identity | Role in infrastructure development |
|---|---|---|
| compiler toolchain | `xim:llvm@23.1.3` | compile/link toolchain; payload libc++ on Linux/macOS |
| editor/toolchain tools | `xim:llvm-tools@23.1.3` | clangd/clang-tidy/clang-format |
| prebuilt dev kit | `xim:llvm-dev@23.1.3` | shared artifact owner: LLVM+Clang headers, `libLLVM`, `libclang-cpp`, CMake, tools |
| runtime libLLVM | `xim:libllvm@23.1.3` | deployed runtime companion for `libLLVM.so.23.1` |
| mcpp LLVM binding | `llvm.dev@23.1.3` (new) | native LLVM headers/link/runtime/tools farm + ABI gate + agent sheet |
| mcpp Clang binding | `llvm.libclang@23.1.3` (new) | native Clang C++ API/tooling/plugin farm + C API when published; depends on `llvm.dev`; ABI gate + agent sheet |
| C++ stdlib source | `llvm.libcxx@23.1.3` | libc++/libc++abi source and std module; not LLVM API; libc++ ABI |
| libstdc++ layer | `gcc.libstdcxx@16.1.0.1` | clang + libstdc++ ABI choice compatible with the kit bindings |
| CMake exception lane | `mcpp.plugins` feature `deps-cmake` (existing) | CMake subprojects driven from `build.mcpp` only when justified |

## Appendix B — Verification commands (expanded with pinned versions during implementation)

```text
# descriptor/index lints
lua5.4 tests/check_package_name.lua pkgs/l/llvm.dev.lua
lua5.4 tests/check_package_name.lua pkgs/l/llvm.libclang.lua
lua5.4 tests/check_mirror_urls.lua pkgs/l/llvm.dev.lua
lua5.4 tests/check_mirror_urls.lua pkgs/l/llvm.libclang.lua
lua5.4 tests/check_xpm_form.lua    pkgs/l/llvm.dev.lua
lua5.4 tests/check_xpm_form.lua    pkgs/l/llvm.libclang.lua
lua5.4 tests/check_platform_version_parity.lua pkgs/l/llvm.dev.lua pkgs/l/llvm.libclang.lua
lua5.4 tests/check_duplicate_versions.lua pkgs/l/llvm.dev.lua pkgs/l/llvm.libclang.lua

# workspace acceptance (Linux)
mcpp test -p llvm-dev
mcpp test -p llvm-libclang
mcpp test -p llvm-libclang-cmake

# package/agent/runtime checks
mcpp info llvm.dev --agent-skill-doc
mcpp info llvm.libclang --agent-skill-doc
mcpp why toolchain
mcpp why runtime
readelf -d <llvm-only tool> | grep -E 'NEEDED|RPATH|RUNPATH'
# assert no libclang-cpp in NEEDED for llvm-only tool
readelf -d <clang tool> | grep -E 'NEEDED|RPATH|RUNPATH'
# assert libclang-cpp.so.23.1 and libLLVM.so.23.1 resolve from farms
# negative: libc++ graph refused before compilation

# xim kit contract tests
pytest tests/l/test_llvm_dev.py -m "static or verify"
```
