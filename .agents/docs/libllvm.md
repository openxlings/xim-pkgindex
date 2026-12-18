# libllvm

`libLLVM.so` as a runtime library, for programs that link LLVM (mesa's llvmpipe/radeonsi use
20.1.7; programs built against an `llvm-dev` kit use the matching version). `status = "stable"`,
no programs, no shims; `exports.runtime.libdirs = { "lib" }` and `sysroot.declare_libs` let a
consumer's RPATH find it without `LD_LIBRARY_PATH`.

- Upstream: https://github.com/llvm/llvm-project (Apache-2.0 WITH LLVM-exception)
- Namespace: `xim`
- Platforms: linux x86_64 and aarch64; macOS arm64 for 23.1.3 (versions differ by platform on
  purpose: `platform_versions_diverge = true`). **No Windows entry**: the Windows kit is static, so
  it has no shared `LLVM` library to be a runtime of (a shared Windows build fails to compile on 23.1.3).

## Source

- Tier: the project's own source release, built by us (`tools/res/graphics/build-llvm-family.sh`
  for 23.1.3; `tools/res/graphics/build-libllvm.sh` for the frozen 20.1.7).
- 23.1.3: `xim:libllvm@23.1.3` is the `libLLVM.so*` of the 23.1.3 `llvm-dev` kit built by
  `build-llvm-family.sh`. The libllvm payload rewrites the library's RUNPATH to `$ORIGIN`
  (the kit keeps `$ORIGIN/../lib`, which resolves to the same `lib/` directory); with that
  field normalized the aarch64 library is byte-identical to the published 23.1.3 kit's
  `libLLVM.so.23.1`, although the two published artifacts come from separate factory runs.
  For x86_64 the earlier published kit carries no debug sections while the factory-built
  library has the compiler's small DWARF sections; their SONAME, symbol version and dynamic
  symbol table match. The build produces both, so `llvm-dev@23.1.3` and `libllvm@23.1.3` are
  the ABI-locked pair (`libLLVM.so.23.1`, symbols `@LLVM_23.1`).
- GLOBAL: `https://github.com/xlings-res/libllvm/releases/download/<v>/libllvm-<v>-linux-<arch>.tar.gz`
- macOS GLOBAL: `https://github.com/xlings-res/libllvm/releases/download/23.1.3/libllvm-23.1.3-macosx-arm64.tar.gz`
  (29 MiB, sha256 `f09825095b9fc0405cf74deeb7b424680bd3ed31d74a37ba634c87a0c676aead`), built
  natively with the macOS kit (`build-llvm-family-native.py`), carrying `lib/libLLVM.23.1.dylib`
  and its symlinks; install name `@rpath/libLLVM.23.1.dylib`, dependencies only `/usr/lib` and
  `/System`. The hook asserts the dylib and does not seal (ELF only); `sysroot.declare_libs` is
  not called on macOS.
- CN: the same path on `gitcode.com/xlings-res/libllvm`, byte-identical (read back and compared).
- Checksums: the `.sha256` sidecars on both hosts; the xpkg's `sha256` equals both.
- Auto-update: yes (`extensions.autoupdate`, `sha256-sidecar`), though a new upstream release
  needs its family build and publication first.

## Linking

Dynamic glibc. `deps = { "xim:gcc-runtime@>=15", "xim:glibc@>=2.44" }` is the measured floor of
the newest payload (23.1.3): `libLLVM.so` imports `cosh`/`sinh` at `GLIBC_2.44`; the C++ symbols
are `GLIBCXX_3.4.30` / `CXXABI_1.3.13`, in gcc-runtime 15.1.0. `deps` is per platform, so 20.1.7
resolves glibc 2.44 too (its asset is unchanged; mesa's SubOS already carries glibc 2.44.3).
`DT_NEEDED` is `libstdc++`, `libgcc_s`, `libc`, `libm`, the loader; rpath `$ORIGIN`.

## What the hooks do

- install: moves the extracted `libllvm-<version>` directory to the install dir, asserts
  `lib/libLLVM.so.*` exists, then `selfcontain.seal`s the payload.
- config: `xvm.add("libllvm")` (release anchor), `sysroot.declare_libs(..., "lib", ...)`.
- uninstall: `xvm.remove("libllvm")`.
- System impact: none outside the package's own directory.

## Verification

The 23.1.3 assets were built by the `res-build` factory (run 49612807431) and published to
both `xlings-res/libllvm` releases (GitHub and GitCode); both hosts were downloaded again and
compared byte for byte (identical to each other and to the factory artifact):

| asset | sha256 |
|---|---|
| `libllvm-23.1.3-linux-x86_64.tar.gz` | `c182d356dd48c722e93f5e7a02b2b02fbe95ce6ed5945ecfa80d9014426bc73e` |
| `libllvm-23.1.3-linux-aarch64.tar.gz` | `2d7b0ffef63304af950c126510a20e8597ca1dc0f59ed398042fb64d5812a092` |

In an isolated home on Linux x86_64, installing the local recipe (`local:libllvm@23.1.3`)
installed glibc, gcc-runtime and the payload, registered the package, placed
`lib/libLLVM.so -> libLLVM.so.23.1` in the install directory, and removed cleanly (a second
remove was a clean no-op). `readelf` on both architectures reports SONAME `libLLVM.so.23.1`,
RUNPATH `$ORIGIN`, symbol version `LLVM_23.1`, and `DT_NEEDED` with no absolute path. The
aarch64 archive was verified by its digest, top-directory layout, ELF machine check and
readelf, and its library matches the published 23.1.3 aarch64 kit's `libLLVM.so.23.1` after
normalizing the kit RUNPATH to `$ORIGIN`; it was not executed on an aarch64 host here. The
x86_64 library matches the published x86_64 kit in SONAME, symbol version and all 47,856
dynamic symbol entries (the kit predates the factory build and has no debug sections; the
2,576-byte DWARF difference does not change the exported ABI). Both archives'
`README.provenance` were scanned and carry no local path, username or hostname (factory
`check_factory_paths` gate included).

## Revision log

- 2026-12-16 — 23.1.3 added on Linux x86_64 and aarch64; `latest` moves to 23.1.3; the glibc
  floor rises to 2.44 (measured on the newest payload); `install()` derives the top directory
  from the version and asserts the library; 20.1.7 stays unchanged for mesa.
