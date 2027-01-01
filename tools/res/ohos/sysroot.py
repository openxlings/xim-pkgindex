#!/usr/bin/env python3
"""Assemble the base packages of OpenHarmony from the official SDK (mcpp SPEC-002 section 2.5).

One package per identity, <arch>-linux-ohos-sysroot; the archive's root is the sysroot:

    mcpp.toml                       the package manifest: provides, [build]
    PROVENANCE.md  NOTICE.txt
    usr/include                     the SDK's C headers, and those of this architecture
    usr/lib/<arch>-linux-ohos       the C library, the start files, the system's interfaces as link
                                    stubs, and the SDK's unwinder
    lib/clang-rt/lib/<arch>-linux-ohos   the compiler run-time: a resource directory of the link

Every file is the SDK's, unmodified. The C++ library is not in it: the SDK's is libc++ 15, which
ships no module sources; the platform package names one built from source.

usage: sysroot.py <out-dir> <sdk native zip> <arch>...
"""
import hashlib, io, json, sys, tarfile, zipfile
from pathlib import Path

ARCHS = ("x86_64", "aarch64")
SDK_CLANG = "15.0.4"          # the version of the SDK's compiler, a directory's name


def place(name: str, triple: str) -> str | None:
    """Where a file of the SDK's `native/` is in the package; None for one that is left out."""
    parts = name.split("/")
    if parts[:2] == ["sysroot", "usr"] and parts[2] in ("include", "lib"):
        own = parts[3] if len(parts) > 3 else ""
        if own.endswith("-linux-ohos") and own != triple:
            return None
        return "/".join(parts[1:])
    if name == f"llvm/lib/{triple}/libunwind.a":
        return f"usr/lib/{triple}/libunwind.a"
    runtime = f"llvm/lib/clang/{SDK_CLANG}/lib/{triple}/"
    if name.startswith(runtime) and name[len(runtime):] in ("clang_rt.crtbegin.o", "clang_rt.crtend.o", "libclang_rt.builtins.a"):
        return f"lib/clang-rt/lib/{triple}/{name[len(runtime):]}"
    return "NOTICE.txt" if name == "NOTICE.txt" else None


def manifest(identity: str, version: str, api: str) -> str:
    return f'''# A base package (mcpp SPEC-002 section 2.5): the package root is the sysroot of {identity}.
[package]
name        = "{identity}-sysroot"
version     = "{version}"
description = "OpenHarmony's SDK {version} (API {api}) for {identity}: the C library, the system's interfaces and the compiler run-time"
license     = "Apache-2.0 AND MIT AND Apache-2.0 WITH LLVM-exception"
provides    = ["mcpp:c-abi=musl", "mcpp:compiler-runtime=compiler-rt"]

[build]
# clang reads the run-time from a resource directory of the link, which this is.
compiler_runtime_dir = "lib/clang-rt"
'''


def provenance(identity: str, version: str, api: str, source: Path, digest: str, left_out: list[str]) -> str:
    return f'''# Provenance

Assembled by `tools/res/ohos/sysroot.py` from the native part of OpenHarmony's SDK {version} (API {api}),

    {source.name}
        sha256 {digest}

which the official archive `ohos-sdk-windows_linux-public.tar.gz` of the release holds
(https://repo.huaweicloud.com/openharmony/os/). Taken without modification: `sysroot/usr`
without the other architectures' directories, `libunwind.a` of `llvm/lib/{identity}` (beside the
C library, where the linker looks), and the start files and built-in functions of the SDK's
compiler-rt. Added: `mcpp.toml` and this file. `NOTICE.txt` is the SDK's.

Left out, because each differs from another in case alone, and a file system without case keeps
one of the two:

''' + "".join(f"    {name}\n" for name in left_out)


def main() -> int:
    out, source, archs = Path(sys.argv[1]), Path(sys.argv[2]), sys.argv[3:] or list(ARCHS)
    digest = hashlib.sha256(source.read_bytes()).hexdigest()
    sdk = zipfile.ZipFile(source)
    about = json.loads(sdk.read("native/oh-uni-package.json"))
    version, api = about["version"], about["apiVersion"]
    for arch in archs:
        identity = f"{arch}-linux-ohos"
        root = f"{identity}-sysroot-{version}"
        files = {"mcpp.toml": manifest(identity, version, api).encode()}
        for entry in sdk.infolist():
            where = None if entry.is_dir() else place(entry.filename.removeprefix("native/"), identity)
            if where is None:
                continue
            if where in files:
                sys.exit(f"{identity}: two files at {where}")
            files[where] = sdk.read(entry)
        # Pairs of netfilter's headers differ in case alone (`xt_MARK.h`, `xt_mark.h`): on a file system without case one
        # would silently replace the other. They are left out, and PROVENANCE.md names them.
        folded = {}
        for name in files:
            folded.setdefault(name.lower(), []).append(name)
        left_out = sorted(name for names in folded.values() if len(names) > 1 for name in names)
        if any("/linux/netfilter" not in name for name in left_out):
            sys.exit(f"{identity}: names that differ in case alone: {' '.join(left_out)}")
        for name in left_out:
            del files[name]
        files["PROVENANCE.md"] = provenance(identity, version, api, source, digest, left_out).encode()
        need = [f"usr/lib/{identity}/{f}" for f in ("crt1.o", "Scrt1.o", "crti.o", "crtn.o", "libc.a", "libc.so", "libunwind.a", "libace_napi.z.so")]
        need += [f"lib/clang-rt/lib/{identity}/{f}" for f in ("clang_rt.crtbegin.o", "clang_rt.crtend.o", "libclang_rt.builtins.a")]
        need += ["usr/include/stdio.h", f"usr/include/{identity}/bits/alltypes.h", "NOTICE.txt"]
        missing = [f for f in need if f not in files]
        if missing:
            sys.exit(f"{identity}: the SDK does not hold {', '.join(missing)}")
        archive = out / f"{root}.tar.xz"
        with tarfile.open(archive, "w:xz", preset=9, format=tarfile.PAX_FORMAT) as tar:
            for name in sorted(files):
                info = tarfile.TarInfo(f"{root}/{name}")
                info.size, info.mode, info.mtime = len(files[name]), 0o644, 0
                tar.addfile(info, io.BytesIO(files[name]))
        print(archive, hashlib.sha256(archive.read_bytes()).hexdigest(), archive.stat().st_size, len(files))
    return 0


if __name__ == "__main__":
    sys.exit(main())
