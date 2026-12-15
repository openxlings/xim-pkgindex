# LLVM 23.1.3 ecosystem completeness: toolchain, runtime and source development kit

Status: design for review, decisions D1–D9 approved on 2026-12-16. This revision records the
decisions, the resulting implementation details, and a self-review from the requirements, ABI,
cross-platform, packaging and testability angles. Nothing here is implemented.
Date: 2026-12-16
Base: xim-pkgindex `main` at `122db9fa` (`origin/main`).
Scope: xim-pkgindex (`pkgs/l/{llvm,llvm-tools,llvm-dev,libllvm,libcxx-headers}.lua`,
`tools/res/`, tests, docs), mcpp-index (`pkgs/l/{llvm.libcxx,llvm.compiler-rt-builtins}.lua`,
`pkgs/s/std-freestanding.lua`, descriptor conventions), and (D7 approved) the release tags of
`mcpplibs/libcxx` and `mcpplibs/compiler-rt-builtins` plus the release assets in `xlings-res/*`.
`openxlings/xpkgindex-update` is also changed (D9 approved): its guard is optimised so a reviewed
PR may advance `latest` to an already-listed newer version, and the workflow pin is bumped.

Non-goals, decided in the preceding review:

- **No LLVM 23.1.8 in this scope.** Upstream 23.1.8 publishes Linux X64/ARM64 and Windows ARM64
  only (no macOS, no Windows x86_64). There is no essential need for it on the 23.1.3 line.
- **No upstream-defect workaround in either index.** LLVM #2116 (`using std::remove` duplicate
  from libc++'s std module; upstream fix llvm/llvm-project#219926, on `main` since 2026-08-31,
  absent from `release/23.x` and 23.1.8) is an upstream defect. Index packages stay byte-pure;
  a project that needs the workaround applies it in its own manifest through mcpp's dependency
  `patches`, or avoids the trigger in its own source.
- **openkal is out of scope.** `openkal-llvm-runtime`, `openkal-musl`, `openkal-platform` and the
  openkal C/C++ ABI are a separate runtime stack; they are not changed or coupled by generic
  LLVM 23.1.3 completeness.
- **mcpp engine is unchanged.** `llvm@23.1.3` is already mcpp's default on the hosts that use
  LLVM (Linux aarch64, macOS, Windows with MSVC, and the openkal/bare-metal provider rows).

How the facts were established:

- *verified*: read at the base above (`pkgs/l/*.lua`, `tests/l/test_llvm*.py`,
  `tools/res/graphics/build-llvm-family.sh`, `tools/res/graphics/res.sh`,
  `.github/scripts/autoupdate-ci.py` and the pinned updater guard at
  `xpkgindex-update@7de05b9`), or checked against upstream LLVM tags on 2026-12-16; the
  22.1.8 `libcxx-headers` archive was downloaded and its layout inspected.
- *from source*: read in mcpp-index `main` and in the source-package repositories at their tags.
- *proposed*: this design.

---

## 0. Core points

1. **Decisions D1–D9 are approved** (section 8). `latest` moves to 23.1.3 across the five generic
   LLVM recipes; `libllvm` and `libcxx-headers` gain 23.1.3; the two generic source packages get
   23.1.3 tags; `std-freestanding` pin is verified and moved; `llvm-dev` covers Linux x86_64 and
   aarch64 at 23.1.3 (aarch64 comes from the same family build as `libllvm`, D6 amended);
   `build-llvm-family.sh`/factory wiring gains `libllvm` 23.1.3 on both Linux architectures;
   hook/assertion hardening ships with the version PRs; `xpkgindex-update`'s guard is optimised
   with tests and its workflow pin is bumped (D9).
2. **Self-review found one cross-repository prerequisite for D1, now approved as D9**:
   the pinned updater guard in `openxlings/xpkgindex-update@7de05b9` rejects `latest` moving to a
   version that already exists in the recipe (`new_v in previous.fields` → "latest must advance
   to a newly appended version"), even for a reviewed PR. For `llvm`, `llvm-tools` and `llvm-dev`
   (whose 23.1.3 entries already exist), the `latest` move cannot pass CI until that guard allows
   a reviewed advance to an existing newer version. D9 approves that optimisation (section 9.1
   gives the rule, tests and pin-bump steps); `libllvm` and `libcxx-headers` are unaffected
   because their 23.1.3 entries are appended in the same change.
3. **23.1.3 is already a complete toolchain**: `xim:llvm` has Linux x86_64/aarch64, macOS arm64
   and Windows x86_64 payloads at 23.1.3 (revision 4), and `xim:llvm-tools` has all three
   platforms. No new toolchain build is required.
4. **Two 23.1.3 companion payloads are completed here, plus the aarch64 development kit**:
   - `xim:libllvm@23.1.3`: the `libLLVM.so.23.1` runtime library matching the 23.1.3 `llvm-dev`
     kit, from the same build, published on GLOBAL + CN for Linux x86_64 and aarch64.
   - `xim:libcxx-headers@23.1.3`: the host-independent libc++ headers + std-module text package
     for cross/freestanding/Windows consumers, one archive for every platform and architecture.
     Its exact 22.1.8 layout was inspected and is recorded in section 2.3 (D4).
   - `xim:llvm-dev@23.1.3` on Linux aarch64: the same `build-llvm-family.sh` run that produces
     the aarch64 `libllvm` produces the aarch64 kit as well, so the existing x86_64-only gap is
     closed for this line at the cost of verifying/publishing the second artifact, not a second
     toolchain architecture design. macOS/Windows kits are analysed in section 9.7 and remain a
     future gap.
5. **The header package is needed on the mcpp-index side indirectly, not as a duplicate package**:
   `std-freestanding`'s Windows dependency names `xim:libcxx-headers@22.1.8` today and moves to
   `@23.1.3` after verifying every listed version (D5). `llvm.libcxx@23.1.3` carries its own
   headers (vendored source package), so there is no separate mcpp-index header package.
6. **The generic source development kit is completed at 23.1.3 in mcpp-index**:
   `llvm.libcxx@23.1.3` and `llvm.compiler-rt-builtins@23.1.3`, based on new 23.1.3 tags in
   `mcpplibs/libcxx` and `mcpplibs/compiler-rt-builtins` (D7 approved). Both are byte-pure
   upstream releases; no workaround is embedded.
7. **The project-side workaround path stays in the project**: a project on `llvm@23.1.3` that
   hits #2116 can depend on `llvm.libcxx@23.1.3` with a dependency-edge `patches` entry for
   `llvm/libcxx/modules/std/cstdio.inc`; mcpp builds a separate variant, BMI cache and lock entry.
   This cannot patch toolchain payloads or `xim:libcxx-headers` (neither is an mcpp source
   dependency). Section 5.3 states exactly what this infrastructure fixes and what it does not.
8. **Cross-platform ABI is one line, one contract**: libc++ ABI v1 (or MSVC STL on Windows MSVC),
   compiler-rt tied to clang 23, `libLLVM.so.23.1`/`@LLVM_23.1` exact pairing, glibc 2.44 floor
   on the source-built LLVM libraries, `gcc-runtime >= 15`, and the packed ABI tag
   `clang23-libcxx23-c++NN`. The compatibility matrix is section 4.

---

## 1. Facts at the base (verified)

### 1.1 xim-pkgindex

| package | current entries at 23.1.3 | `latest` | gap |
|---|---|---|---|
| `llvm` | Linux x86_64/aarch64 (`23.1.3-r3`, revision 4); macOS arm64 (`23.1.3-r3`, revision 4); Windows x86_64 (`23.1.3-r4`, revision 4, floor 4); 23.1.6 Linux/Windows only | `22.1.8` (all three) | move to `23.1.3` |
| `llvm-tools` | Linux x86_64/aarch64, macOS arm64, Windows x86_64 | `22.1.8` (all three) | move to `23.1.3` |
| `llvm-dev` | Linux x86_64 kit 23.1.3 (source-built, one build with matching `libllvm`); plus 22.1.8 kit and frozen 20.1.7.1 mesa bundle | `22.1.8` | move to `23.1.3`; add Linux aarch64 kit 23.1.3 (D6 amended) |
| `libllvm` | only 20.1.7 (Linux x86_64/aarch64) | `20.1.7` | add 23.1.3; hook hardcodes `os.mv("libllvm-20.1.7", dir)` |
| `libcxx-headers` | only 22.1.8 (one archive, all platforms) | `22.1.8` | add 23.1.3 |

Relevant current contracts:

- `llvm.lua` Linux `deps = { "xim:glibc@>=2.39", "xim:linux-headers@5.11.1", "xim:zlib@1.3.1",
  "xim:libxml2@2.13.5", "xim:gcc-runtime@15.1.0" }`; `platform_versions_diverge = true` because
  macOS has no 23.1.6 entry. The payload is a carve of upstream's release with clang/lld/binutils,
  compiler-rt, builtin headers, libc++ (Linux/macOS) and `share/libc++/v1/std` modules; Windows
  ships no libc++ (MSVC STL). The install hook writes `clang.cfg`/`clang++.cfg` (strict managed
  header search on Linux; `xcrun` SDK on macOS) and registers the payload's programs and libc++.
- `llvm-dev.lua` is currently a Linux x86_64-only development kit (`status = "dev"`, no programs, no shims):
  headers, shared `libLLVM.so` and `libclang-cpp.so`, `llvm-config`, `lib/cmake/llvm` and
  `lib/cmake/clang`, targets X86/AMDGPU/SPIRV. Its measured floors are `glibc >= 2.44` and
  `gcc-runtime >= 15` (newest symbols `GLIBC_2.44`, `GLIBCXX_3.4.30`, `CXXABI_1.3.13`,
  `GCC_3.4`). `.agents/docs/llvm-dev.md` states the kit and matching `libllvm` come from one build
  (`build-llvm-family.sh`), that `libLLVM.so.<major>.<minor>` and `@LLVM_<major>.<minor>` lock
  the pair, and that the 22/23 `libllvm` tarball is made but not published.
- `libllvm.lua` has `deps = { "xim:gcc-runtime@>=15", "xim:glibc@>=2.38" }`,
  `exports = { runtime = { libdirs = { "lib" } } }`, and `config()` calls
  `sysroot.declare_libs(..., "lib", ...)`. Its `install()` moves a hardcoded `libllvm-20.1.7`.
- `libcxx-headers.lua` is one host-independent text archive under `xpm.source` (same sha256 on
  every platform/arch), no programs, `xvm.add` release anchor only; `install()` asserts both
  `include/c++/v1/algorithm` and `share/libc++/v1/std/array.inc`; `config()` deliberately does
  not publish headers into the subos sysroot; the recipe deliberately has no `ci` block because
  the archive is a human repack step.
- 22.1.8 `libcxx-headers` archive layout (downloaded and inspected): top-level
  `libcxx-headers-22.1.8/`, `include/c++/v1/**` (headers; no `__config_site`),
  `share/libc++/v1/std.cppm`, `share/libc++/v1/std.compat.cppm`, `share/libc++/v1/std/*.inc`
  (110 files incl. `cstdio.inc`), `share/libc++/v1/std.compat/*.inc`; 1910 tar entries total.

### 1.2 mcpp-index

| package | current | 23.1.3 status | notes |
|---|---|---|---|
| `llvm.libcxx` | `22.1.8.1~.3`, vendored `llvmorg-22.1.8` | absent | `provides ["hosted-standard-library", "mcpp:c++-abi=libc++"]`, `requires ["mcpp:compiler=llvm"]`; platforms linux/macos/ios; generated `std.cppm`/`std.compat.cppm`; `std-module-flags` uses `-I llvm/libcxx/modules` |
| `llvm.compiler-rt-builtins` | `22.1.8.1~.6`, vendored `llvmorg-22.1.8` | absent | `provides ["mcpp:compiler-runtime=compiler-rt"]` |
| `std-freestanding` | `0.5.2` | unchanged source | Windows dep `xim:libcxx-headers@22.1.8` (per-platform `xpm.deps`, applies to every listed version) |
| `openkal-llvm-runtime` | `0.22.2` (openkal family) | out of scope | openkal-only runtime; separate version group |

`mcpp` uses `llvm@23.1.3` as its default on macOS, Windows/MSVC, Linux aarch64 and the
openkal/bare-metal provider rows, and as mcpp's own self-build pin on those rows. On Linux
x86_64 mcpp's default toolchain is GCC, with `llvm@23.1.3` available explicitly.

### 1.3 #2116

- Upstream PR llvm/llvm-project#219926 (`[C++20] [Modules] Correct the redecl chain`) is merged on
  `main` (2026-08-31, `08eb97dea196ec5bc76c231c97e7810bfe86ec4b`); no `release/24.x` branch exists
  yet, and `release/23.x` (including 23.1.8) has the old `ASTReaderDecl.cpp` and the duplicate
  `using std::remove _LIBCPP_USING_IF_EXISTS;` in `libcxx/modules/std/cstdio.inc`.
- The same `cstdio.inc` is present in libc++ 22.1.8 and 23.1.3, and inside both `llvm.libcxx`'s
  vendored source and the would-be 23.1.3 libc++ headers/std-module payload.
- Decision: do not patch any index package or toolchain payload. A project-side workaround goes
  through mcpp's dependency patches (section 5.2).

---

## 2. xim-pkgindex changes

### 2.1 Move `latest` to 23.1.3 on the generic LLVM line (D1)

For each of `pkgs/l/llvm.lua`, `pkgs/l/llvm-tools.lua`, `pkgs/l/llvm-dev.lua`, `pkgs/l/libllvm.lua`
and `pkgs/l/libcxx-headers.lua`, set every platform's `["latest"] = { ref = "23.1.3" }`.
Published version entries, URLs and digests stay untouched; `latest` has only ever moved forward
and 23.1.3 has verified payloads on every platform of every package.

On Linux and Windows, `llvm` also has a 23.1.6 entry. `latest` stays 23.1.3 because `latest` is
the line default and must resolve on every platform; 23.1.6 remains selectable by exact version
only. This is documented beside the `latest` line in `llvm.lua` so the alias and "highest version
in the table" are not confused.

**CI dependency, approved as D9**: see section 9.1 for the pinned `xpkgindex-update` guard
that currently requires a `latest` target to be newly appended rather than already listed. D9
approves optimising that guard so a reviewed PR may advance `latest` to an existing newer
version; after that change and its workflow pin bump, `llvm`, `llvm-tools` and `llvm-dev` move
in a reviewed PR. `libllvm` and `libcxx-headers` append 23.1.3 in the same PR that moves
`latest`, so they satisfy even the current guard.

Static tests to add: each of the five recipes has `latest` equal to a version it lists, and the
five latest refs agree on 23.1.3. Update `tests/l/test_llvm_dev.py` (it already accepts 22.1.8 and
23.1.3 as kit versions) to pin the actual latest; add the corresponding latest assertions to
`tests/l/test_llvm.py`, `test_llvm_tools.py` and the two new test files.

### 2.2 `xim:libllvm@23.1.3` (runtime library companion, D2/D3/D8)

What it is: the run-time half of the 23.1.3 LLVM/Clang development build, the same
`libLLVM.so*` as the 23.1.3 `llvm-dev` kit with its RUNPATH rewritten to `$ORIGIN` (the kit
keeps `$ORIGIN/../lib`, resolving to the same `lib/` directory). SONAME, symbol version and
dynamic symbol table match; aarch64 is byte-identical after normalizing the RUNPATH, while
the earlier published x86_64 kit differs only in debug sections. One build produces both, so
`llvm-dev` and `libllvm` of the same version form the ABI-locked pair (`libLLVM.so.23.1`,
symbols `@LLVM_23.1`).

Actions:

1. **Asset, both Linux architectures (D2)**:
   - x86_64 already comes out of `tools/res/graphics/build-llvm-family.sh 23.1.3` as
     `libllvm-23.1.3-linux-x86_64.tar.gz` (top directory `libllvm-23.1.3`).
   - aarch64: the resource factory must build it in the same release. `build-llvm-family.sh`
     currently refuses any architecture other than x86_64; extend it to run in a native aarch64
     SubOS (same gcc 15, cmake 4.5.1, ninja, python, patchelf inputs; `arch.sh` already supplies
     `ARCH`), measure the aarch64 floors from the payload and keep the existing scrub/payload
     checks. The same run also emits `llvm-dev-23.1.3-linux-aarch64.tar.gz` (section 2.4, D6
     amended: publish it as well; the two artifacts share one source build, though the factory
     currently has one `what` per job — see section 9.2 for the two-entry/unified-job choice).
     The factory's `what = libllvm` dispatch in `tools/res/graphics/res.sh` currently calls
     `build-libllvm.sh` (the mesa 20.1.7 line) and must route family versions (22.1.8/23.1.3) to
     `build-llvm-family.sh` and publish its `dist/libllvm-<v>-linux-<arch>.tar.gz` instead of the
     kit; `tools/res/build.sh` provenance chooses the same script name; add `libllvm 23.1.3
     x86_64`, `libllvm 23.1.3 aarch64`, and `llvm-dev 23.1.3 aarch64` to
     `.github/res-build-matrix.json`. `tools/res/inputs.txt` already carries
     `llvm-project 23.1.3 c44186...`.
   - Publish both archives with `.sha256` sidecars to `github.com/xlings-res/libllvm` and
     `gitcode.com/xlings-res/libllvm` tag `23.1.3` (GLOBAL + CN, read back and compare).
2. **Recipe and hook (D8)**: add `["23.1.3"]` with GLOBAL/CN URLs and per-arch sha256; move
   `latest` to 23.1.3. Generalise `install()` in the same PR: derive the extracted top directory
   from the archive/version (`libllvm-<version>`) instead of moving the hardcoded
   `"libllvm-20.1.7"`, and assert `lib/libLLVM.so.*` exists before sealing. Keep
   `selfcontain.seal`, `exports.runtime.libdirs`, `sysroot.declare_libs`, `xvm.add`/`xvm.remove`.
3. **Dependencies/floors (D3)**: raise the platform `deps` to the measured floors of the newest
   payload: `xim:gcc-runtime@>=15`, `xim:glibc@>=2.44`. `deps` is per platform, so 20.1.7
   resolves glibc >= 2.44 as well; its asset is untouched and mesa's SubOS already supplies it —
   the same rationale `.agents/docs/llvm-dev.md` records for the `llvm-dev` floor. Document the
   floor in the recipe comment.
4. **ABI/test**: verify `lib/libLLVM.so.23.1` exists and its newest symbols are `LLVM_23.1`; the
   library's `DT_NEEDED` stays `libstdc++`, `libgcc_s`, `libc`, `libm`, loader; `$ORIGIN` rpath;
   `cmp` against the `libLLVM.so*` inside the published 23.1.3 kit; install in an isolated
   `XLINGS_HOME` and link a small program (or use the kit's CMake consumer); test
   install/uninstall and xvm registration. 20.1.7 remains installable for mesa.
5. **Compatibility**: mesa 26.2.8 remains pinned to `libllvm@20.1.7` and is unaffected; programs
   linking LLVM lock the exact `libllvm`/`llvm-dev` pair (major.minor is the ABI unit, exact
   version is the lock rule).

### 2.3 `xim:libcxx-headers@23.1.3` (cross/freestanding header companion, D4)

What it is: the host-independent text payload of libc++ headers and std-module sources, for hosts
or targets whose LLVM payload does not carry them (notably the Windows LLVM payload, which uses
MSVC STL, and cross/freestanding targets). One archive serves every host and architecture.

**D4 exact layout (verified from the 22.1.8 archive)**: top directory `libcxx-headers-23.1.3/`;
`include/c++/v1/**` (headers only; **no `__config_site`**, because it is host/target-specific and
cross consumers synthesize it); `share/libc++/v1/std.cppm`; `share/libc++/v1/std.compat.cppm`;
`share/libc++/v1/std/*.inc`; `share/libc++/v1/std.compat/*.inc`. Repack from the 23.1.3 libc++
content (the published 23.1.3 LLVM payload's `include/c++/v1` and `share/libc++` tree, or the
equivalent files from `llvm-project-23.1.3.src.tar.xz` plus generated module sources), stripping
any host `__config_site`; verify every file is text, no ELF/Mach-O/PE; record provenance
(upstream tag, source archive/asset digest, files taken) in the archive; pack with
`libcxx-headers-<version>/` top dir and publish to `xlings-res/libcxx-headers` GLOBAL + CN with
`.sha256` sidecar. The repack remains a human/one-off step (no `ci` block, as today).

Recipe and hook (D8):

- add `["23.1.3"]` to the `linux`, `macosx` and `windows` blocks with the same sha256 (one archive
  for all hosts/arches); move `latest` to 23.1.3; keep `strip = 1`, the `xpm.source` template, the
  release anchor only (`xvm.add`), no sysroot publication;
- strengthen `install()`'s two-half assertion in the same PR: `include/c++/v1/algorithm`,
  `share/libc++/v1/std/array.inc`, `share/libc++/v1/std/cstdio.inc`,
  `share/libc++/v1/std.cppm`, `share/libc++/v1/std.compat.cppm` (and a `std.compat/*.inc`
  anchor), matching the layout above;
- **#2116**: the 23.1.3 text contains the upstream duplicate `using std::remove`; no workaround
  is baked in (section 5). Users of toolchain payload or this header package avoid the trigger in
  project source, or use a source package through mcpp's dependency patches.

### 2.4 `llvm-dev` and `llvm-tools` (D1/D6 amended)

- `llvm-dev` 23.1.3 already exists as the Linux x86_64 kit; its `latest` moves to 23.1.3 and
  `.agents/docs/llvm-dev.md` records that 23.1.3 `libllvm` is now published and what the
  exact-pair lock rule is.
- **Linux aarch64 kit (D6 amended)**: publish `llvm-dev-23.1.3-linux-aarch64.tar.gz` to
  `xlings-res/llvm-dev` GLOBAL + CN with its `.sha256` sidecar; it comes out of the same
  `build-llvm-family.sh 23.1.3` aarch64 run that produces `libllvm` 23.1.3 aarch64. In
  `pkgs/l/llvm-dev.lua`:
  - `archs = {"x86_64", "aarch64"}` (package-level union, as `llvm.lua` does with its older
    x86_64-only versions);
  - `["23.1.3"]` becomes a per-architecture entry (`x86_64 = { url=..., sha256=... }`,
    `aarch64 = { url=..., sha256=... }`), **keeping the published x86_64 URL and digest byte for
    byte**; the updater's `gains_architectures` rule accepts this as adding an artifact without
    repacking the existing one (the x86_64 asset and digest are untouched; revision may rise if
    the client offers the new arch, but not required);
  - update `extensions.autoupdate.resources` URL mapping to the per-arch template used by
    `llvm.lua` once both architectures exist (future patch releases of the line must publish
    both arches; the already-listed 22.1.8 / 20.1.7.1 entries stay x86_64-only);
  - tests: `test_llvm_dev.py` updates its per-version digest regex to per-arch, asserts both
    regions for both arches on 23.1.3 and the `latest` value; `verify` tests still locate
    `lib/libclang-cpp.so`, `bin/llvm-config`, libLLVM etc. from the payload (layout is identical
    on both arches; build-llvm-family's top directory is `llvm-dev-23.1.3` on either arch).
- **macOS / Windows kits remain out of this design** (analysed in section 9.7): the Linux family
  build cannot produce them; Windows upstream release has no shared libLLVM C++ DLL contract;
  macOS needs either a native build or a verified upstream-full-release repack and a macOS
  verification path. They stay listed as an explicit future gap, not silently claimed.
- `llvm-tools` 23.1.3 exists on all three platforms; only `latest` moves.

### 2.5 Package notes and tests

- Update `.agents/docs/llvm-dev.md`'s LLVM-line table/verification where `latest`, `libllvm` and
  platform coverage (Linux x86_64 + aarch64, macOS/Windows gap) are stated; add a short package
  note for `libllvm` and `libcxx-headers` (or extend the existing notes) stating source, ABI,
  platforms, install/uninstall and system impact.
- Add static/verify tests for `libllvm` and `libcxx-headers` following `tests/l/test_llvm.py`
  (`tests/l/test_libllvm.py`, `tests/l/test_libcxx_headers.py` — neither exists on the base),
  and update `test_llvm_dev.py`/`test_llvm_tools.py` latest assertions.
- Existing repository checks still apply: `check-revision.sh`, `check-dep-namespace.sh`,
  `check-arch.sh`, platform-version parity, CN URL checks.

---

## 3. mcpp-index changes

### 3.1 `llvm.libcxx@23.1.3` (source C++ layer, D7)

- **Release**: publish a `23.1.3` tag in `mcpplibs/libcxx` from `llvmorg-23.1.3`, with the
  vendored `llvm/libcxx`, `llvm/libcxxabi`, `llvm/libc` subset, regenerated
  `generated/__config_site`, `generated/std.cppm`, `generated/std.compat.cppm`; every file under
  `llvm/` byte-identical to the upstream tag and recorded in `llvm/UPSTREAM-REV` (the libc++ 23
  source list and `llvm/libc` paths must be verified against the tag, not copied from 22.1.8).
  Mirror the tag tarball to `gitcode.com/mcpp-res/libcxx`; add the descriptor version entry with
  GLOBAL/CN URLs and sha256. Existing `22.1.8.x` entries stay byte-identical.
- **Contract**: `provides ["hosted-standard-library", "mcpp:c++-abi=libc++"]`,
  `requires ["mcpp:compiler=llvm"]`, `standard = "c++23"`, platforms `linux`, `macos`, `ios`;
  std-module flags keep `--no-default-config`, `-nostdinc++`, `-I llvm/libcxx/modules`; headers,
  std module and library are one release by construction. It carries its own libc++ headers, so
  it does not depend on `xim:libcxx-headers`.
- **No workaround in the package**: keep upstream's `cstdio.inc` bytes; the project that hits
  #2116 adds a dependency-edge patch (section 5.2). Verify with the project-side patch that the
  patched variant builds, imports `std`, and links.
- **Tests/qualification**: build and run `import std`, `std::unordered_map`, `std::atomic`
  examples under `llvm@23.1.3` on Linux glibc, macOS, and iOS build rows; run the libc++ repo CI
  for the 23.1.3 tag; index lint, mirror reachability and every-listed-version checks.

### 3.2 `llvm.compiler-rt-builtins@23.1.3` (D7)

- Publish a `23.1.3` tag in `mcpplibs/compiler-rt-builtins` vendoring `compiler-rt/lib/builtins`
  at `llvmorg-23.1.3` (byte-identical verification; verify the 23.1.3 file set and keep the
  existing iOS/Darwin and freestanding selections); mirror to
  `gitcode.com/mcpp-res/compiler-rt-builtins`; add the descriptor version entry.
  `provides ["mcpp:compiler-runtime=compiler-rt"]`.
- It pairs with `llvm.libcxx@23.1.3` on iOS/bare-metal rows (and any target where the payload
  has no suitable archive); hosted Linux/macOS projects still use the toolchain payload's
  compiler-rt. Existing `22.1.8.x` entries stay.

### 3.3 Does mcpp-index need `libcxx-headers`? (D5)

Yes, indirectly, and not as a duplicate package:

- `llvm.libcxx` carries the full libc++ headers in its vendored source, so a new
  `llvm.libcxx-headers` package is unnecessary.
- `std-freestanding@0.5.2` declares on Windows
  `deps = { "xim:libcxx-headers@22.1.8" }`; that is the one mcpp-index descriptor that consumes
  the xim header package. To close the 23.1.3 line it should resolve `@23.1.3`.
- Constraint: `xpm.<platform>.deps` is platform-level, not version-level; changing the pin
  changes it for every listed `std-freestanding` version (0.2.0–0.5.2). The existing recipe notes
  that the pin is exact because the same clang reads the headers.
- **D5 resolution**: verify every listed `std-freestanding` version against
  `xim:libcxx-headers@23.1.3` (Windows and the freestanding rows), including the synthesized
  `__config_site` path; when the whole matrix passes, move the pin to `@23.1.3` in a dedicated
  reviewed change. If an older version genuinely cannot use 23.1.3 headers, keep 22.1.8 for it
  and record the per-version-deps limitation rather than silently changing a published version's
  dependency. `std-freestanding`'s source repository itself needs no change for a descriptor pin
  change.

### 3.4 Source-build dependency and ABI declaration conventions

To keep source development closed (supporting the 23.1.3 line rather than changing it):

- Descriptor build tools (`cmake`, `make`, `perl`, `python`, `ninja`, `patchelf`) are declared
  under `deps = { build = { ... } }` and looked up with the bare name in `pkginfo.build_dep(...)`;
  runtime/target deps stay under `runtime`/`deps`. Migrate the existing mixed flat lists as a
  separate cleanup, not inside the 23.1.3 version PRs.
- A source package that binds a C++ stdlib (prebuilt/hook-built) declares
  `requires = ["mcpp:c++-abi=libstdc++"]` (or the libc++ equivalent / `visibility = "private"`
  island); a provider declares `provides = ["mcpp:c++-abi=..."]`; compiler-family needs use
  `requires = ["mcpp:compiler=llvm"]`. These are accepted in inline descriptors (`provides`,
  `requires` table form) and should be documented and linted.
- `gcc.libstdcxx` (16.1.0.1) stays unchanged; verify the clang 23.1.3 + libstdc++ 16.1.0 path
  as the "clang with libstdc++ ABI" control.

---

## 4. Cross-platform and ABI consistency matrix (23.1.3 line)

### 4.1 Platform/target matrix

| Platform / target | Compiler / linker | C++ stdlib provider (default) | Runtime contract | 23.1.3 completeness pieces |
|---|---|---|---|---|
| Linux x86_64, aarch64 (glibc) | clang 23.1.3 + lld, managed glibc/linux-headers, `-nostdlibinc` cfg | payload libc++ (headers/libs/std modules); `llvm.libcxx@23.1.3` alternative (graph `c++-abi`) | `llvm` deps glibc/linux-headers/zlib/libxml2/gcc-runtime 15.1.0; `libllvm`/`llvm-dev` glibc >= 2.44, gcc-runtime >= 15; libc++ ABI v1 (`libc++.so.1`, `libc++abi.so.1`, libatomic injected) | `llvm`, `llvm-tools`, `llvm-dev` (x86_64 + aarch64), `libllvm` (both arches), `libcxx-headers`; source packages `llvm.libcxx` + `compiler-rt-builtins` |
| macOS arm64 (Mach-O) | clang 23.1.3 + ld64.lld; SDK located through `xcrun`; deployment target | payload libc++ headers/libs; `llvm.libcxx@23.1.3` for graph-provided libc++ (iOS rows too) | self-contained payload; `$ORIGIN`/loader paths handled by carve; no libatomic; `LD64`/deployment min carried by driver | `llvm`, `llvm-tools`, `libcxx-headers`; source packages as above (macOS/iOS) |
| Windows x86_64 (MSVC ABI / PE) | clang 23.1.3 (clang-cl) + lld-link + lld names; MSVC toolset/SDK required for host row | MSVC STL (payload ships no libc++); `llvm.libcxx` is not claimed on Windows | UCRT/MSVC CRT contract (`toolchain-coupled` default in mcpp); `xim:llvm` payload has no libc++ | `llvm`, `llvm-tools`; `libcxx-headers` for cross/freestanding use only |
| Cross / freestanding / iOS | clang 23.1.3 + target sysroot/toolchain | graph-supplied libc++ (`llvm.libcxx@23.1.3`) and/or `std-freestanding` + `xim:libcxx-headers@23.1.3`; compiler-rt builtins from `llvm.compiler-rt-builtins@23.1.3` when the payload lacks it | one C++ runtime per process; `-nostdinc++`, hidden visibility, `-nostdlib++` for graph c++-abi; headers/inc/lib same release | source packages 23.1.3, `libcxx-headers` 23.1.3, `std-freestanding` pin decision |
| openkal | its own openkal-platform toolchain pin (`llvm@23.1.3` as compiler only) | `openkal-llvm-runtime` (openkal family) | openkal-musl/kernel-abi/openkal layers; **outside this design** | none |

### 4.2 ABI rules

1. **LLVM libraries**: `libLLVM.so.23.1`, symbols `@LLVM_23.1`; `llvm-dev` and `libllvm` of a
   version are produced by the family build and expose the same SONAME, symbol version and
   dynamic symbol table (the libllvm payload normalizes the RUNPATH to `$ORIGIN`, the kit
   keeps `$ORIGIN/../lib`; aarch64 is byte-identical after normalization). ABI unit is
   major.minor; a consumer locks the exact `libllvm`/`llvm-dev` pair. 20.1.7 remains the mesa
   pin.
2. **C++ standard library**: ABI v1 (`libc++.so.1`/`libc++abi.so.1`, Apple's `libc++.1.dylib`
   not used when graph-supplied); headers, std module and library from one release; one runtime
   per process enforced by mcpp layers. `gcc.libstdcxx` is the explicit alternative when a
   package requires libstdc++ ABI.
3. **Compiler runtime**: compiler-rt builtins are tied to compiler/LLVM version; a source
   package's `llvm.compiler-rt-builtins@23.1.3` pairs with clang 23.1.3; the payload's
   compiler-rt remains the default on hosted rows.
4. **C library / runtime floors**: the 23.1.3 toolchain payload uses the declared `xim:glibc`
   floor (`>=2.39` recipe; the only aarch64 provider is glibc 2.44.3), `linux-headers@5.11.1`,
   `zlib@1.3.1`, `libxml2@2.13.5`, `gcc-runtime@15.1.0`. Source-built `llvm-dev`/`libllvm`
   measure `GLIBC_2.44`, `GLIBCXX_3.4.30`, `CXXABI_1.3.13`, `GCC_3.4`; their `deps` floors are
   `glibc >= 2.44`, `gcc-runtime >= 15`.
5. **Packed ABI tag**: `mcpp pack` records `triple-clang23-libcxx23-c++NN` (or MSVC STL on the
   MSVC row); patch releases in the 23.1 line keep `clang23-libcxx23`, so fine-grained version
   identity comes from the exact dependency/lock, not the tag.
6. **Version immutability**: published version entries and assets never change. New payloads
   are new versions (`23.1.3` entries for `libllvm`/`libcxx-headers`; source package versions
   `<upstream>[.<packaging-revision>]`); a metadata-only recipe change is a `revision`/`floor`,
   not used as a workaround here.

---

## 5. Usage scenarios and the #2116 workaround boundary

### 5.1 Scenarios

1. **Generic toolchain user** (Linux, macOS, Windows): `xlings install llvm` resolves latest
   23.1.3; mcpp projects use `[toolchain] default = "llvm@23.1.3"` (or the platform defaults);
   clang/lld, C++23 and `import std`/`std.compat` run from the payload; `llvm-tools` supplies
   clangd/clang-format/clang-tidy.
2. **Program linking LLVM/Clang as a library**: install the 23.1.3 `llvm-dev` kit (build-only,
   Linux x86_64 or aarch64) and the matching `libllvm@23.1.3` (runtime); use
   `find_package(LLVM/Clang)` or `llvm-config`; lock exact versions; do not place `llvm-dev` in
   a shipped payload's runtime closure.
3. **Source development of the C++ standard library / std module**: depend on
   `llvm.libcxx@23.1.3` (and `llvm.compiler-rt-builtins@23.1.3` where the payload lacks a
   compiler runtime); mcpp adopts its headers, std module and objects as the graph's
   `c++-abi=libc++`; the toolchain provides clang. Use the dependency-edge `patches` mechanism
   for project-local libc++ source changes.
4. **Cross/freestanding/Windows-header use**: `xim:libcxx-headers@23.1.3` gives the headers and
   std-module text without a target payload; `std-freestanding` points at it on Windows;
   consumers point `-isystem` at it; it is never injected into the subos sysroot.
5. **ABI-sensitive mixes**: use `gcc.libstdcxx` when a prebuilt/static component requires
   libstdc++; never mix libc++ and libstdc++ providers in one program (mcpp refuses); openkal
   projects use their own runtime stack unchanged.

### 5.2 #2116 project-side workaround (no index workaround)

- A project built with `llvm@23.1.3` that needs the libc++ std module and hits the upstream hang
  can add the generic source package to its own manifest and patch its vendored source:

  ```toml
  [toolchain]
  default = "llvm@23.1.3"

  [dependencies]
  "llvm.libcxx" = {
    version = "23.1.3",
    patches = ["patches/0001-libcxx-std-cstdio-remove.patch"],
  }
  ```

- The patch is a unified diff relative to the package root, e.g. commenting out
  `using std::remove _LIBCPP_USING_IF_EXISTS;` in
  `llvm/libcxx/modules/std/cstdio.inc` (exact context required; no fuzz). mcpp records the patch
  set as a variant (`<version>+p<digest>`), builds its std module and objects in a separate
  cache, records the patch in `mcpp.lock` and the SBOM, and keeps `--locked` checkable.
- This path requires a source dependency. It cannot patch `xim:llvm`'s installed payload nor
  `xim:libcxx-headers` (both are xim payloads); a project not using `llvm.libcxx` must avoid the
  trigger in its own source or wait for the upstream fix (LLVM 24, or a release/23.x backport).
- The dependency-patches feature is mcpp >= 2026.11 (the index CI pin 2026.12.13.2 has it);
  paths are relative to the project manifest, versions are exact pins, and a project that reaches
  both a patched and an unpatched `llvm.libcxx` (or another c++-abi provider) is refused.
- Verification of the workaround must test both the hang case and the C `std::remove(const char*)`
  overload after the declaration is removed from the std module surface; the patch is temporary
  and retires with the upstream compiler fix.
- Documentation of the patch (path, version it applies to, exact failure) belongs in the
  package/issue docs; no code or payload in either index carries it.

### 5.3 Does this infrastructure plus patches solve #2116?

Answer with the scope split, so the issue is not over-claimed:

| Consumer | Infrastructure + project patches | Verdict |
|---|---|---|
| mcpp project on `llvm@23.1.3`, Linux glibc or macOS/iOS, that adds `llvm.libcxx@23.1.3` with the `cstdio.inc` patch and rebuilds the std module | Graph supplies libc++ headers, patched std module and library from one patched variant (`-nostdlib++`); the duplicate `using std::remove` is gone from the module interface; the hang trigger is removed | **Covered**, subject to the acceptance tests in section 7 (hang reproducer, C `std::remove` overload, reduced BMI, `std::atomic`/`unordered_map`, lock/SBOM) |
| mcpp project on `llvm@23.1.3` that keeps the toolchain's built-in libc++ and adds no dependency | No dependency edge to patch; payload stays upstream-pure by policy | **Not covered by the patch mechanism**: avoid the trigger in project source, opt into `llvm.libcxx`, or wait for upstream fix |
| Consumer of `xim:libcxx-headers@23.1.3` (cross/freestanding/Windows, manual std module use) | It is an xim payload, not an mcpp source dependency; `patches` cannot reach it; the 23.1.3 text still contains upstream `cstdio.inc` | **Not covered** by dependency patches; a project compiling its own copy of the std module can apply the same patch there, otherwise wait for upstream |
| openkal project (`openkal-llvm-runtime`) | Separate runtime stack, out of scope | **Not covered** here; upstream fix/backport or an openkal-side decision |
| Windows MSVC hosted project | MSVC STL, not libc++ | Not affected by #2116 |
| Upstream #2116 / PR #2117 | Package-side workaround is deliberately not implemented; upstream fix is llvm/llvm-project#219926 on main, first release 24.0.0 (or a release/23.x backport) | **Open until upstream**; this design adds a documented project-side mitigation, not a package fix |

The infrastructure therefore meets the requirements **for projects that adopt the source libc++
kit and its dependency patch** and gives them a reproducible, lockable, auditable workaround without
polluting either index. It does not globally fix every user of the existing toolchain payload or
the xim header payload, and it does not change the fact that the root cause is an upstream Clang
bug.

---

## 6. Prerequisites and scope additions (D7 approved)

These are release/tag steps, not index code changes, but the 23.1.3 completeness claim depends on
them:

| prerequisite | where | why |
|---|---|---|
| `libllvm-23.1.3-linux-{x86_64,aarch64}.tar.gz` + sidecars | `xlings-res/libllvm` GLOBAL + CN | publish the 23.1.3 runtime half of the kit |
| `llvm-dev-23.1.3-linux-aarch64.tar.gz` + sidecar | `xlings-res/llvm-dev` GLOBAL + CN | close the aarch64 kit gap from the same family build (D6 amended) |
| `libcxx-headers-23.1.3.tar.xz` + sidecar | `xlings-res/libcxx-headers` GLOBAL + CN | 23.1.3 header/std-module text archive |
| `mcpplibs/libcxx` tag `23.1.3` + CN mirror | GitHub tag archive, `gitcode.com/mcpp-res/libcxx` | source package `llvm.libcxx@23.1.3` |
| `mcpplibs/compiler-rt-builtins` tag `23.1.3` + CN mirror | GitHub tag archive, `gitcode.com/mcpp-res/compiler-rt-builtins` | source package `llvm.compiler-rt-builtins@23.1.3` |
| `openxlings/xpkgindex-update` D9 optimisation + workflow pin bump | xpkgindex-update repo + `.github/workflows/{ci-candidates,xpkgindex-update}.yml` pin | allows a reviewed `latest` move to an already-listed newer version (`llvm`, `llvm-tools`, `llvm-dev`) with tests and spec update |
| `tools/res/inputs.txt` digest for 23.1.3 source (`c44186...`) | xim-pkgindex | already present for `llvm-dev`; reuse for `libllvm`/aarch64 family build |

`openkal-org/openkal-llvm-runtime` is **not** in this list (out of scope).

---

## 7. Implementation order and verification

1. **Prerequisites** (section 6): land the approved D9 `xpkgindex-update` guard optimisation
   with its tests and bump the workflow pin; produce and publish `libllvm` 23.1.3
   (x86_64 + aarch64), `llvm-dev` 23.1.3 (aarch64), and `libcxx-headers` 23.1.3; tag
   `mcpplibs/libcxx` and `mcpplibs/compiler-rt-builtins` at 23.1.3 and mirror both.
2. **xim-pkgindex, `latest` move PR**: `llvm`, `llvm-tools`, `llvm-dev` latest -> 23.1.3; tests,
   recipe note, `.agents/docs/llvm-dev.md` update; no asset change. Runs after D9 and the pin
   bump.
3. **xim-pkgindex, `libllvm` 23.1.3 PR**: factory dispatch/script changes for both arches (D2),
   publish assets, add entry, generalize `install()` in the same PR (D8), raise floor (D3), tests:
   isolated install/uninstall, xvm registration, `libLLVM.so.23.1` soname/symbols, byte-compare
   with kit, `$ORIGIN` closure, consumer link; static test that latest is 23.1.3.
4. **xim-pkgindex, `llvm-dev` 23.1.3 aarch64 PR** (D6 amended): add the aarch64 asset to the
   existing 23.1.3 entry as a per-arch resource (x86_64 URL/digest unchanged per
   `gains_architectures`), update `archs`/autoupdate template/tests/docs; verify the kit on an
   aarch64 host.
5. **xim-pkgindex, `libcxx-headers` 23.1.3 PR**: repack/publish archive with the D4 layout, add
   entries on all platforms, strengthened assertions in the same PR (D8), tests: install style
   checks on each platform, same sha across platforms, text-only content, `-isystem` compile.
6. **mcpp-index PR(s)**: after source tags, register `llvm.libcxx@23.1.3` and
   `llvm.compiler-rt-builtins@23.1.3`, run lib-cache/consumer tests under `llvm@23.1.3`; add the
   project-side patch documentation/example and the acceptance test for a patched
   `llvm.libcxx@23.1.3` variant (section 5.3); in a separate change verify every listed
   `std-freestanding` version then update the Windows `libcxx-headers` pin (D5); source-build
   dependency/ABI convention docs and lint as a separate cleanup.
7. **Verification matrix**: `tests/l/test_llvm.py`, `test_llvm_tools.py`, `test_llvm_dev.py`,
   new `test_libllvm.py`, `test_libcxx_headers.py`, static/verify/isolation/lifecycle markers;
   repository checks (`check-revision.sh`, `check-dep-namespace.sh`, `check-arch.sh`);
   `res-build`/asset read-back on GLOBAL + CN; mcpp-index lint, mirror-cn-reachable,
   every-listed-version and relevant workspace member tests; openkal untouched and not run.
   CI guard compatibility: every `pkgs/*` PR runs the updater guard; `llvm`/`llvm-tools`/
   `llvm-dev` latest PR depends on D9's guard change and pin bump; the new-version PRs declare
   their versions in the same change as `latest` so the existing guard accepts them; the
   `llvm-dev` aarch64 PR uses the existing `gains_architectures` allowance.
8. **Deliverables summary**: no engine or openkal changes; no 23.1.8 entry; no #2116 patch in
   index payloads; 23.1.3 completeness means the five xim recipes aligned on 23.1.3, the two
   missing xim companion assets published, the aarch64 `llvm-dev` kit published, the two generic
   mcpp-index source packages released on the same line with the header dependency question
   closed, plus the updater-guard optimisation (D9) needed to perform the approved latest moves.

---

## 8. Resolved decisions (approved 2026-12-16)

- **D1 — `latest` = 23.1.3 on all five xim LLVM recipes**: approved. `llvm`, `llvm-tools`,
  `llvm-dev`, `libllvm`, `libcxx-headers` all move; 23.1.6 remains explicit only. Requires the
  section 9.1 updater-guard change for the three recipes whose 23.1.3 entry already exists.
- **D2 — `libllvm@23.1.3` on both Linux architectures**: approved. Extend
  `build-llvm-family.sh` and the `libllvm` factory dispatch to build/publish aarch64 in the same
  release; the same aarch64 family run also supplies the `llvm-dev@23.1.3` aarch64 kit (D6
  amended).
- **D3 — raise `libllvm` floors to `glibc >= 2.44`, `gcc-runtime >= 15`**: approved; applies to
  the platform's 20.1.7 entry too (asset untouched, resolves 2.44 for mesa), documented in the
  recipe.
- **D4 — `libcxx-headers@23.1.3` exact layout**: approved; mirror the verified 22.1.8 layout
  (`include/c++/v1/**` without `__config_site`, `share/libc++/v1/std.cppm`,
  `std.compat.cppm`, `std/*.inc`, `std.compat/*.inc`), text-only, one sha all hosts/arches,
  human repack with provenance, no `ci` block.
- **D5 — `std-freestanding` Windows `libcxx-headers` pin**: approved with the verification gate:
  test every listed version against 23.1.3 headers, then move the pin in a dedicated change; fall
  back to keeping 22.1.8 with the per-version-deps limitation recorded.
- **D6 — `llvm-dev` coverage (amended 2026-12-16)**: approved as Linux x86_64 **and aarch64** for
  23.1.3; the aarch64 kit is published from the same `build-llvm-family.sh` run that makes
  `libllvm` 23.1.3 aarch64, and the existing 23.1.3 entry gains the aarch64 artifact keeping the
  x86_64 URL/digest unchanged (`gains_architectures`). macOS/Windows dev kits remain a
  documented future gap (analysis in section 9.7).
- **D7 — source repositories in scope**: approved; `mcpplibs/libcxx` and
  `mcpplibs/compiler-rt-builtins` publish 23.1.3 tags (and CN mirrors), which mcpp-index
  registers. `openkal-org/openkal-llvm-runtime` stays out of scope.
- **D8 — hook/assertion hardening ships together**: approved; `libllvm` `install()` generalises
  archive extraction; `libcxx-headers` `install()` strengthens assertions, each in its version PR.
- **D9 — `xpkgindex-update` guard optimisation (approved 2026-12-16)**: implement the reviewed
  `latest`-advance rule in `openxlings/xpkgindex-update` with tests and documentation, bump the
  workflow `UPDATER_COMMIT` pin, and then move the three existing-version recipes' `latest` in a
  reviewed index PR. Details in section 9.1.

---

## 9. Self-review (multi-angle)

### 9.1 Packaging/CI: `latest` move to an existing version — D9 optimisation (approved)

Verified against the pinned `xpkgindex-update@7de05b9fa1eb24993b9fb734c21f1be2a80d55f0`
(`adapters/xim_pkgindex.py`, `guard()`), which `ci-candidates.yml` runs on every `pkgs/*` PR with
`--reviewed` for non-`auto/bump-*` branches:

```python
if version_key(new_v) <= version_key(old_v) or new_v in previous.fields:
    raise Invalid('latest must advance to a newly appended version')
```

- `llvm.lua`, `llvm-tools.lua`, `llvm-dev.lua` already contain 23.1.3 in `previous.fields`, so a
  reviewed PR moving `latest` 22.1.8 -> 23.1.3 fails CI **even with `--reviewed`**. Removing
  `autoupdate` does not help: a missing autoupdate policy raises "latest movement requires the
  advance policy".
- `libllvm.lua` and `libcxx-headers.lua` append 23.1.3 in the same PR, so `new_v not in
  previous.fields` and the existing guard accepts them.
- **D9 approved**: optimise `openxlings/xpkgindex-update` according to its own specification:
  - **Automatic** changes (`auto/bump-*` candidates and the updater's own writer) keep the
    current append-only rule: `latest` may move only to a newly appended version;
  - **Reviewed** changes (`reviewed=True`) may advance `latest` to an already-listed version
    when: `version_key(new_v) > version_key(old_v)` strictly; `new_v` exists in every platform
    block that carries `latest`; the version entry itself is preserved (or grows only through
    an allowed `revision`/`floor` correction or `gains_architectures`); the complete required
    platform resource matrix of the target is honoured (all configured resources verified);
    `latest` is never removed, never moves backwards, and the existing rule that every platform
    with `latest` advances to the same target (unless `divergence = "platform"`) still holds.
  - Add unit tests to `xpkgindex-update`: reviewed advance to existing newer version accepted;
    unreviewed advance to existing version rejected; backwards/equal rejected; target missing
    rejected; missing platform rejected; existing version entry changes rejected; plus keep the
    existing append-only tests green. Update the updater's docs/spec text for the policy.
  - After the updater PR lands, bump `UPDATER_COMMIT` in
    `.github/workflows/ci-candidates.yml` and `.github/workflows/xpkgindex-update.yml` (and any
    other pinned copy) and run `pytest tests/test_autoupdate_audit.py
    tests/test_autoupdate_workflow.py` plus the guard on a dry-run copy of the latest change.
  - `llvm`, `llvm-tools`, `llvm-dev` latest PRs then pass with `--reviewed`; `xpkgindex-update`'s
    scheduled candidate path still only appends new versions.
- Note: `gains_architectures` already allows the `llvm-dev@23.1.3` aarch64 addition without
  repacking the published x86_64 artifact, so that PR does not need a revision/floor change.

### 9.2 Factory/build: `libllvm` 23.1.3 is not wired today

- `tools/res/graphics/res.sh` routes `what == libllvm` to `build-libllvm.sh` (the mesa 20.1.7
  line) and `what == llvm-dev` to `build-llvm-family.sh`; the family script's `dist/libllvm-*.tar.gz`
  is currently discarded. Publishing `libllvm@23.1.3` requires routing family versions of
  `libllvm` to `build-llvm-family.sh` and selecting the libllvm artifact (and provenance text),
  without changing the 20.1.7 path.
- `build-llvm-family.sh` exits early for `ARCH != x86_64`; aarch64 support must be added and
  exercised on an aarch64 runner/SubOS. The factory has aarch64 runners and the inputs
  (gcc 15.1.0, cmake 4.5.1, ninja, python, patchelf, glibc/linux-headers payloads) exist; the
  build uses ~30 GB and must fit the 350-minute llvm-family timeout.
- **aarch64 `llvm-dev` comes from the same family build (D6 amended)**: `build-llvm-family.sh`
  writes both `llvm-dev-23.1.3-linux-aarch64.tar.gz` and `libllvm-23.1.3-linux-aarch64.tar.gz`.
  The factory currently builds one `what` per matrix job (`llvm-dev` takes the kit, `libllvm`
  takes the library; `res.sh` routes `llvm-dev` to the family script); adding `libllvm 23.1.3
  x86_64`, `libllvm 23.1.3 aarch64` and `llvm-dev 23.1.3 aarch64` to the matrix is the simple
  path, at the cost of running the same source build twice per architecture (`llvm-dev 23.1.3
  x86_64` already exists). A factory optimisation to upload both outputs of one run to two
  release repositories can follow, but is not required to close the gap; each job stays within
  the 350-minute family timeout and ~30 GB workspace. Note in the PR whether the two aarch64
  jobs run as two matrix entries or a shared build; document the chosen one.
- `tools/res/inputs.txt` already has the 23.1.3 source digest (`c44186...`); no new source input
  is needed for `libllvm`/`llvm-dev`. `libcxx-headers` repack needs its upstream/payload digest
  recorded in provenance (the repack is a human step).
- Risk: aarch64 `llvm-dev`/`libllvm` share the same build checks (kit assertions + runtime
  closure); the aarch64 job's time and disk are the same order as x86_64, but aarch64 runners
  may be slower; measure with the factory run and record the job duration.

### 9.3 `libllvm`/`llvm-dev` ABI and floor consistency

- Raising `libllvm` deps to `glibc>=2.44` applies to 20.1.7 (platform-level deps). Checked
  against `.agents/docs/llvm-dev.md`: 20.1.7's only consumer is the mesa SubOS, which already
  carries glibc 2.44; the asset is untouched. The aarch64 provider is glibc 2.44.3; x86_64
  resolves the 2.44+ payloads. Keep the comment explaining the per-platform floor.
- `libllvm` is exported as a runtime library (`exports.runtime.libdirs` and
  `sysroot.declare_libs`), while `llvm-dev` is build-only and has no programs. The payloads have
  the same `libLLVM.so.23.1` bytes by construction; installed together they are one ABI pair, and
  a shipped payload must not carry `llvm-dev` in its runtime closure.
- `llvm-dev`'s own `libLLVM` and `libllvm` must not be mixed across versions: the exact-pair rule
  is already in `.agents/docs/llvm-dev.md`; update it now that `libllvm` 23.1.3 is published.

### 9.4 `libcxx-headers` layout and its consumers

- The downloaded 22.1.8 archive confirms: headers in `include/c++/v1` without `__config_site`;
  module text in `share/libc++/v1/std.cppm`, `std.compat.cppm`, `std/*.inc` (110 files),
  `std.compat/*.inc`; top dir `libcxx-headers-<version>`. The 23.1.3 archive must be generated
  with the same shape and verified text-only. The existing package's comment that
  `__config_site` is intentionally absent for cross targets still holds and must be preserved.
- `std-freestanding` synthesizes its own `__config_site` and reads headers with `-isystem`; D5's
  verification must cover the synthesized config and all listed package versions (0.2.0–0.5.2).
  Because xim `xpm.deps` is platform-level, a pin change affects every old version; the review
  gate is to run the version matrix first, not to silently change published behavior.
- `libcxx-headers` provides no compiler/runtime dependency and injects nothing into the sysroot;
  a consumer must not assume it supplies `libc++` libraries. The 23.1.3 text still carries the
  upstream #2116 duplicate; no workaround is baked in.

### 9.5 mcpp-index source packages: correctness and patch mechanics

- `llvm.libcxx@23.1.3` must regenerate `__config_site`, `std.cppm`, `std.compat.cppm` from
  libc++ 23.1.3, not reuse 22.1.8 outputs: the libc++ 23 source file list and `llvm/libc`
  shared-utility paths may differ; run the repo's build/`import std` tests on Linux glibc, macOS,
  and iOS rows before tagging.
- `llvm.compiler-rt-builtins@23.1.3` must verify the builtins file set against `llvmorg-23.1.3`
  and preserve the Apple/iOS selection and freestanding source filters; the existing 22.1.8
  packaging revisions stay immutable.
- The dependency patch path is checked against mcpp's semantics:
  - version dependency `llvm.libcxx` is a source package, so `patches` applies; the patch root is
    the package manifest root (`mcpp.toml` at archive root), so paths are
    `llvm/libcxx/modules/std/cstdio.inc`; the applier is exact/no-fuzz;
  - variant/cache/BMI identity includes the patch digest, and `mcpp.lock`/SBOM record the patch;
    the engine must accept the patched variant as the graph's `c++-abi=libc++` provider — add a
    test for this specifically;
  - one program cannot hold both the patched and unpatched variant; projects sharing the patch
    must declare it on every edge;
  - the patch is outside the indexes (docs/issue artifact), and no index package or payload
    contains it.
- Acceptance for the #2116 mitigation: run the two-file reproducer (`B.cppm` importing `std`,
  `A.cppm` with `module; #include <vector>` + `import B` + `std::remove`) with reduced BMI under
  `llvm@23.1.3` both unpatched (reproduces the hang) and patched (finishes), plus an
  `import std` test exercising `std::remove(const char*)` alongside algorithm `std::remove` and
  `std::atomic`/`unordered_map`; record the observed behavior of the C overload.

### 9.6 Requirements coverage and residual gaps

- **Runtime closure**: payload libc++/compiler-rt, `libllvm`, glibc/linux-headers/zlib/libxml2/
  gcc-runtime, `libatomic` in the carve, all declared; `libllvm` and `llvm-dev` floor measured.
- **Source development closure**: `llvm.libcxx@23.1.3`, `compiler-rt-builtins@23.1.3`,
  `libcxx-headers@23.1.3`, `llvm-dev@23.1.3` (Linux x86_64 + aarch64), `gcc.libstdcxx` control;
  macOS/Windows `llvm-dev` remain an explicit gap (analysis in section 9.7) and are not claimed.
- **Toolchain closure**: `llvm@23.1.3` complete on all three platforms; `latest` moves after the
  D9 updater-guard optimisation; `llvm-tools` aligned; no 23.1.8.
- **ABI consistency**: libc++ ABI v1; libLLVM major.minor exact pair; compiler-rt tied to clang;
  ABI tag `clang23-libcxx23`; glibc 2.44/gcc-runtime 15 floors; published versions immutable.
- **#2116**: project-side mitigation is real only for projects using `llvm.libcxx@23.1.3` (or
  another patchable source c++-abi package) on supported platforms; default toolchain payload
  users, xim `libcxx-headers` consumers, openkal users, and the upstream bug itself are not
  globally fixed by this infrastructure (section 5.3). This limitation must be stated when the
  issue is updated; it is not a reason to reintroduce an index workaround under the approved
  policy.
- **Residual risks**: D9 guard implementation/pin acceptance (9.1); aarch64 factory build/disk/
  time and whether one or two matrix jobs run the same build (9.2); libc++ 23 source/config
  regeneration (9.5); `std-freestanding` old-version compatibility (9.4); C `std::remove`
  workaround semantics (9.5); `llvm-dev` macOS/Windows gap (9.7).

### 9.7 `llvm-dev` macOS/Windows gap analysis (not added in this scope)

The aarch64 gap is closed by the same Linux source build as `libllvm`; the other two platforms
cannot be produced by that build and are deliberately left as a future gap:

- **macOS arm64**: `build-llvm-family.sh` builds on Linux/glibc with gcc 15 and produces
  ELF/glibc artifacts; a macOS kit needs Mach-O dylibs with `@rpath`/`@loader_path` install
  names, an Apple SDK deployment target, and verification on a macOS runner. Two viable paths,
  both separate work: (1) build from `llvm-project-23.1.3.src.tar.xz` natively on macOS with the
  same `LLVM_BUILD_LLVM_DYLIB`/`CLANG_LINK_CLANG_DYLIB` configuration and a macOS factory job;
  (2) repack the upstream `LLVM-23.1.3-macOS-ARM64.tar.xz` full release if it carries
  `include/`, `lib/cmake`, `libLLVM*.dylib`, `libclang-cpp*.dylib`, `llvm-config` (must be
  downloaded and verified; `23.1.6`/`23.1.8` publish no macOS asset). Neither is required for
  the generic 23.1.3 completeness promised here, and each needs its own ABI/deployment-target
  verification (`llvm-dev` recipe currently has only a Linux `xpm` block and glibc deps).
- **Windows x86_64**: upstream Windows release ships static LLVM libraries, `LLVM-C.dll` and
  `libclang.dll`, not the shared C++ `libLLVM.dll`/`libclang-cpp.dll` flavour; the design's
  "one shared flavour, ABI-locked `libLLVM` + kit" cannot be met by a simple repack. A Windows
  kit needs a native MSVC/Clang build and a separate shared-DLL/export contract; it is deferred.
- Both gaps are recorded in `.agents/docs/llvm-dev.md` and here; when one is undertaken, it gets
  its own version entry (upstream version + platform-specific asset), tests on that platform,
  and does not change the Linux x86_64/aarch64 artifacts.

### 9.8 Privacy and path hygiene in assets and design documents (PR review gate)

**No local absolute paths, usernames, hostnames, e-mail addresses, tokens, or other
build-machine personal information may ship in packaged/build assets, provenance files, design
documents, or PR text/logs.** The consumer of a package or a design note has none of those
tools or accounts; a leaked path makes the artifact machine-specific (and fails on the next
machine), and a leaked identity is a privacy defect even when the bytes work.

- **Built/packaged assets**: the resource factory's existing scrub and path gates must pass for
  `llvm-dev`/`libllvm` (`tools/res/graphics/scrub-builder-paths.py`,
  `neutralize-build-paths.py`, `check_factory_paths` in `tools/res/build.sh`); the payload's
  `README.provenance` records source/config/tool versions but no builder home, workspace path,
  hostname or user. For `libcxx-headers`, the repacked archive's `README.provenance` and every
  file are checked text-only and free of build-machine paths/usernames. Source tags under
  `mcpplibs/libcxx` and `mcpplibs/compiler-rt-builtins` keep only upstream files plus the
  manifest; no local path or account is committed there. If an asset ever needs a path, it is
  rewritten to a relocatable form (`$ORIGIN`, package-relative paths), never recorded as a
  local absolute path.
- **Design documents and package notes**: `.agents/docs/**` records relative repository paths,
  upstream versions and public URLs only — no absolute paths rooted in a user's home
  directory, a scratch directory, or a factory workspace; no builder username, hostname,
  e-mail address or token. PR descriptions, commit messages and posted logs are cleaned
  before posting (an edit keeps old history), as AGENTS.md requires.
- **PR review check**: the reviewer greps the changed recipes, package notes, design records,
  provenance scripts and PR body/logs for local absolute paths (home-directory, scratch or
  factory-workspace prefixes), usernames, hostnames and e-mail addresses before approving; an
  asset whose provenance or strings contain them is a blocker, not a follow-up. The factory
  gates and the design-record scan are the automated half; the PR review is the backstop for
  docs and text.
- **Verification commands** (run before posting a PR):

  ```bash
  grep -rnE '[/](home|Users|tmp|w)[/]|gfxwork|[A-Za-z0-9._-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}' \
      .agents/docs/<changed-notes>.md pkgs/<changed-recipes>.lua
  tar -xOzf <asset>.tar.gz '*/README.provenance' \
      | grep -nE '[/](home|Users|tmp|w)[/]|gfxwork'
  ```

  The second command must print nothing; the first must print no local path or personal
  address (public upstream URLs, package identifiers with `@` and public maintainer links are
  fine).

## 10. Implementation record (2026-12-16)

One pull request per repository (final state):

| repository | PR | merged commit | result |
|---|---|---|---|
| `openxlings/xpkgindex-update` | #21 | `e5f4375ad387349f49a829101bdbbc5b4c43a6f4` | reviewed `latest` promotion to an existing newer version; 256 tests pass, CI ubuntu/windows/macos green |
| `mcpplibs/compiler-rt-builtins` | #5 | `c9f4a02deaaa9ef4fcbc6f229c67495b114d2c3b` | 23.1.3 builtins from `llvmorg-23.1.3`, tag `23.1.3` at `fbc974a`; M-profile, iOS and ok-image CI green; M-profile selects `arm/thumb1/addsf3.S`; ok-image CI invokes the source-built mcpp explicitly |
| `mcpplibs/libcxx` | #2 | `464c488dc025ec5b26cff417a434d2d6d9971722` | 23.1.3 libc++/libc++abi sources, tag `23.1.3` at `577323e`; `standard = "c++26"`; Linux, aarch64 macOS and all iOS/ios-sim rows green |
| `mcpplibs/mcpp-index` | #1053 | `f297c3bafcca5faada25ce8e6e1d1acd9aeaa06c` | `llvm.libcxx@23.1.3`, `llvm.compiler-rt-builtins@23.1.3`, `std-freestanding` Windows `xim:libcxx-headers@23.1.3` pin, project-side #2116 patch example; lint, scan, mirror-cn-reachable, every-listed-version and linux/macos/windows workspace green |
| `openxlings/xim-pkgindex` | this PR | branch head | `latest` 23.1.3 on `llvm`, `llvm-tools`, `llvm-dev`; `libllvm@23.1.3` x86_64+aarch64; `libcxx-headers@23.1.3` all platforms; family factory routing both architectures; updater pin `e5f4375`; design notes, tests and docs |

Published resources (gitany; read back from GitHub and GitCode and compared byte for byte
with the factory artifact):

| asset | sha256 | source |
|---|---|---|
| `libcxx-headers-23.1.3.tar.xz` | `9158458a5f5b0ed3cfd93eef69255b6a58da3f2fd3bd868f40eb091cc35f7376` | repack of `llvm-23.1.3-r3-linux-x86_64.tar.gz` |
| `libllvm-23.1.3-linux-x86_64.tar.gz` | `c182d356dd48c722e93f5e7a02b2b02fbe95ce6ed5945ecfa80d9014426bc73e` | factory run 49612807431 |
| `libllvm-23.1.3-linux-aarch64.tar.gz` | `2d7b0ffef63304af950c126510a20e8597ca1dc0f59ed398042fb64d5812a092` | factory run 49612807431 |
| `llvm-dev-23.1.3-linux-aarch64.tar.gz` | `df4805221b1000dfbc54bcb572948d92bb8fd6a26cb3fd4ce8cbf5ca145a43dc` | factory run 49631198373 after the `check_factory_paths` fix |

Source tags: `mcpplibs/libcxx` tag `23.1.3` (`577323e`), `mcpplibs/compiler-rt-builtins` tag
`23.1.3` (`fbc974a`); both archives mirrored under `gitcode.com/mcpp-res` with identical bytes.

Deviations and notes recorded during implementation:

- The factory's `check_factory_paths` regex matched the English word `scratchpad` anywhere;
  LLVM 23's `include/llvm/Frontend/OpenMP/OMPIRBuilder.h` prose uses it, so both llvm-dev
  jobs failed packaging. The needle now matches `scratchpad` only as a path component
  (`/scratchpad`, `scratchpad/`), with a regression test in `tests/test_res_hygiene.py`;
  `llvm-dev 23.1.3` was rebuilt after the fix (factory run 49631198373, 1h23m aarch64 and
  1h26m x86_64 duplicate).
- `libllvm`'s payload rewrites the kit library's RUNPATH to `$ORIGIN` (the kit keeps
  `$ORIGIN/../lib`). The aarch64 kit and library from separate runs are byte-identical after
  normalizing that field; the earlier published x86_64 kit carries no debug sections while
  the factory-built x86_64 library carries the compiler's small DWARF sections. Both pairs
  match in SONAME, symbol version and all dynamic symbols (47,856 entries).
- Privacy/path check (section 9.8): every new/changed recipe, document, test and assertion
  was scanned for local paths, usernames, hostnames and e-mail addresses; the packaged
  `README.provenance` files of the four new 23.1.3 family archives were scanned clean; the
  published bytes were read back and compared. PR descriptions and this record carry no
  local absolute path or personal identifier.
- Missing `.sha256` sidecars on already-published `xlings-res/llvm` assets referenced by the
  recipes (`llvm-tools` 23.1.3 x86_64/macOS/Windows, `llvm` 23.1.3-r3 all four assets, and
  `llvm-23.1.3-r4-windows-x86_64.zip` on GitCode) were published with gitany to both hosts so
  `verify --reviewed` can check every configured resource; the archives themselves were not
  changed.
- CI hygiene fixes needed to get this PR green: `tests/l/test_libcxx_headers.py`'s synthesized
  `__config_site` now defines `_LIBCPP_HARDENING_MODE_DEFAULT 2` and
  `_LIBCPP_ASSERTION_SEMANTIC_DEFAULT 2` (required by libc++ 23's `__assertion_handler`); the
  toolchain-consumer smoke workflow refreshes the package index before installing `mcpp`
  (the stale bundled index selected an mcpp that the current `openkal` package refuses);
  `tests/l/test_libllvm.py` accepts the RUNPATH the client writes on install (dependency
  closure inside `XLINGS_HOME`) and keeps the `$ORIGIN`-only assertion on the packaged
  archive; `tests/l/test_libcxx_headers.py` compiles through `-isystem` only with Clang 21+
  (libc++ 23's minimum supported compiler) and skips on older host clangs.

---

## Appendix A — Package matrix

| package (index) | version | source | platforms | provides / role | current latest -> proposed |
|---|---|---|---|---|---|
| `xim:llvm` | 23.1.3 | upstream release carve | Linux x86_64/aarch64, macOS arm64, Windows x86_64 | clang/lld/binutils/compiler-rt/libc++ + std modules (no libc++ on Windows) | 22.1.8 -> 23.1.3 |
| `xim:llvm-tools` | 23.1.3 | upstream release carve | Linux x86_64/aarch64, macOS arm64, Windows x86_64 | clang-format/clang-tidy/clangd | 22.1.8 -> 23.1.3 |
| `xim:llvm-dev` | 23.1.3 | source build (one build with libllvm) | Linux x86_64 + aarch64 | headers, libLLVM/libclang-cpp, llvm-config, CMake packages; build-only | 22.1.8 -> 23.1.3 |
| `xim:libllvm` | 23.1.3 (new) | same build as llvm-dev kit | Linux x86_64 + aarch64 | libLLVM.so.23.1 runtime, exact pair with kit | 20.1.7 -> 23.1.3 |
| `xim:libcxx-headers` | 23.1.3 (new) | repack of 23.1.3 libc++ headers/std-module text | all platforms, arch-independent | cross/freestanding/Windows headers, no sysroot injection | 22.1.8 -> 23.1.3 |
| `llvm.libcxx` | 23.1.3 (new) | `mcpplibs/libcxx` tag from llvmorg-23.1.3 | linux, macos, ios | source libc++/libc++abi, `c++-abi=libc++`, own headers and std module | 22.1.8.3 -> 23.1.3 |
| `llvm.compiler-rt-builtins` | 23.1.3 (new) | `mcpplibs/compiler-rt-builtins` tag from llvmorg-23.1.3 | all platforms | `compiler-runtime=compiler-rt` | 22.1.8.6 -> 23.1.3 |
| `std-freestanding` | 0.5.2 (pin change after D5 matrix) | source repo | all | freestanding std subset; Windows dep on `xim:libcxx-headers` | pin verified then 23.1.3 |
| `openkal-llvm-runtime` | out of scope | openkal-org | openkal | openkal `c++-abi`/`compiler-runtime` | untouched |

## Appendix B — Verification commands (after assets exist)

```bash
# xim-pkgindex static/lifecycle/verify (choose the isolated-home harness used by the repo)
pytest tests/l/test_llvm.py tests/l/test_llvm_tools.py tests/l/test_llvm_dev.py \
       tests/l/test_libllvm.py tests/l/test_libcxx_headers.py -m "static or isolation" -q
bash .github/scripts/check-revision.sh
bash .github/scripts/check-dep-namespace.sh
bash .github/scripts/check-arch.sh

# release read-back (GLOBAL vs CN) is performed by the publishing step; the digest is the
# sha256 sidecar beside each asset, never re-hashed from a different source.

# mcpp-index (after the 23.1.3 tags exist)
#  - lint / mirror-cn-reachable / every-listed-version
#  - tests installing llvm.libcxx@23.1.3 and llvm.compiler-rt-builtins@23.1.3 under llvm@23.1.3
#  - a project with patches on llvm.libcxx@23.1.3: import std works, mcpp.lock names the
#    variant and patch digest, and the unpatched failure is recorded upstream.
#  - the patched variant is the graph's c++-abi=libc++ provider; C std::remove and algorithm
#    std::remove both pass under import std; reduced BMI path is covered.
```
