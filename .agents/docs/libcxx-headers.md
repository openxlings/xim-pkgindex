# libcxx-headers

The host-independent libc++ headers and std-module export tables as plain text, for cross,
freestanding and Windows hosts whose LLVM payload ships no libc++ (or no suitable headers).
`status = "stable"`, no programs; `xvm.add` release anchor only, nothing injected into the subos
sysroot.

- Upstream: https://github.com/llvm/llvm-project (Apache-2.0 WITH LLVM-exception)
- Namespace: `xim`
- Platforms: one archive serves every host and architecture (linux/macosx/windows entries carry
  the same sha256). 23.1.3 is the Linux x86_64 payload's libc++ header tree; no `__config_site`
  (cross consumers synthesize it; `mcpplibs/std-freestanding` does).

## Source

- Tier: repack of the published LLVM release payload (a human/one-off step; no `ci` block).
- 23.1.3: taken from `llvm-23.1.3-r3-linux-x86_64.tar.gz` of `xlings-res/llvm`
  (`sha256 7fe4389e2a376d1a82bd6ecf225cbaf8c0a5af8accf96a4f091cb643aacaa08c`), unmodified:
  `include/c++/v1/**` (1688 files) and `share/libc++/v1/**` (133 files: `std.cppm`,
  `std.compat.cppm`, `std/*.inc`, `std.compat/*.inc`). `README.provenance` inside the archive
  records the source, counts and checks (all UTF-8 text; no ELF/Mach-O/PE).
- GLOBAL: `https://github.com/xlings-res/libcxx-headers/releases/download/<v>/libcxx-headers-<v>.tar.xz`
- CN: the same path on `gitcode.com/xlings-res/libcxx-headers`, byte-identical.
- Checksums: the `.sha256` sidecars; one sha256 for every platform/arch.
- Auto-update: no `ci` block; `extensions.autoupdate` records the release source, but a new
  version is a repack, not a fetch.

## What the hooks do

- install: spec 3 places the payload; the hook asserts both halves and the module sources:
  `include/c++/v1/algorithm`, `share/libc++/v1/std/array.inc`, `std/cstdio.inc`,
  `std.cppm`, `std.compat.cppm`, `std.compat/cassert.inc`.
- config: `xvm.add("libcxx-headers")` only — deliberately not published into the subos sysroot.
- uninstall: `xvm.remove`.
- System impact: none outside the package's own directory.

## #2116

The 23.1.3 text still carries upstream's duplicate `using std::remove _LIBCPP_USING_IF_EXISTS;`
in `share/libc++/v1/std/cstdio.inc`; no workaround is baked in. The upstream fix is
llvm/llvm-project#219926 (main since 2026-08-31; first release 24.0.0 or a 23.x backport). A
project using the source package `llvm.libcxx@23.1.3` can apply a project-side dependency patch;
this header payload itself is not an mcpp source dependency.

## Revision log

- 2026-12-16 — 23.1.3 added with the D4 layout (and a provenance file); `latest` moves to
  23.1.3; the install hook asserts the module sources and both export tables; 22.1.8 stays.
