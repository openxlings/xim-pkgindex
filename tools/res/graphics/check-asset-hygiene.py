#!/usr/bin/env python3
"""Reject a payload that carries builder paths or undeclared dependencies.

    check-asset-hygiene.py <payload-dir> --platform macosx|windows|linux
        [--needle VALUE ...] [--readobj PATH] [--vc-runtime forbid|toolset|declared]
        [--json]

The design is D8 of
.agents/docs/2026-12-18-llvm-infrastructure-windows-macos-supplement-design.md.
This is the last gate before an archive is packed or accepted: a finding is a
hard failure, not a warning.

Path check: every regular file is read as bytes. Known build-machine or
private paths (the needles passed by the build script, plus home-directory
patterns) are rejected. Findings report the relative file and byte offset,
never the matched text, so a CI log cannot echo a private path.

Dependency check (macOS and Windows):
  macOS    every Mach-O's load commands are read with `otool -L`. Allowed
           dependencies are the system's (`/usr/lib`, `/System`) or payload
           relative (`@rpath`, `@loader_path`, `@executable_path`).
  Windows  every PE image's imports are read with `llvm-readobj
           --coff-imports`. Allowed imports are Windows system DLLs, the
           the MSVC runtime DLLs when `--vc-runtime` allows them, or a DLL
           shipped in the payload itself. Anything else is an undeclared
           dependency. `--vc-runtime` (design D11): `forbid` (default) rejects
           any VC runtime import; `toolset` is for a build-only kit whose
           consumers build against the same MSVC toolset; `declared` is for a
           payload whose recipe declares `xim:vcruntime`. The runtime DLLs are
           never bundled; the flag only says how the import is covered, and the
           recipe test (not this scanner) checks the declaration exists.

Exit status: 0 clean, 1 findings, 2 usage or missing scanner tool.
"""
from __future__ import annotations

import argparse
import json
import os
import re
import shutil
import subprocess
import sys
from dataclasses import asdict, dataclass
from pathlib import Path

HOME_PATTERNS = (
    ("posix-home", re.compile(rb"(?:/home/|/Users/)[A-Za-z0-9._-]+/")),
    ("windows-user", re.compile(rb"[A-Za-z]:\\Users\\[^\\\s\"\0]+\\", re.I)),
    ("macos-temp", re.compile(rb"/private/(?:var/folders|tmp)/[A-Za-z0-9._-]+/")),
)

# Windows system components imported by LLVM/Clang tools and DLLs.
WINDOWS_SYSTEM_DLLS = frozenset({
    "advapi32.dll", "bcrypt.dll", "comdlg32.dll", "crypt32.dll", "dbghelp.dll",
    "gdi32.dll", "imagehlp.dll", "iphlpapi.dll", "kernel32.dll", "ole32.dll",
    "oleaut32.dll", "psapi.dll", "rpcrt4.dll", "secur32.dll", "shell32.dll",
    "shlwapi.dll", "user32.dll", "version.dll", "winhttp.dll", "winmm.dll", "ws2_32.dll",
    "ntdll.dll", "ucrtbase.dll",
})
WINDOWS_VC_RUNTIME_DLLS = frozenset({
    "concrt140.dll", "msvcp140.dll", "msvcp140_atomic_wait.dll",
    "msvcp140_codecvt_ids.dll", "vcomp140.dll", "vcruntime140.dll",
    "vcruntime140_1.dll",
})
WINDOWS_API_SET_PREFIX = "api-ms-win-"

# Users that documentation and help texts use as an example (upstream's
# `set-xcode-analyzer` says "e.g. /Users/foo/checker-1"). They name nobody, so the
# generic home-directory patterns skip them; a real builder path is still caught
# by the exact needles and by every other user name.
PLACEHOLDER_USERS = frozenset({
    "foo", "bar", "baz", "user", "username", "name", "you", "me", "example",
    "yourname", "your-name", "someone", "joe", "jdoe", "test",
})


@dataclass(frozen=True)
class Finding:
    kind: str          # "path" | "dependency"
    file: str
    detail: str        # pattern label / dependency name; never a private path
    offset: int | None = None


def is_macho(path: Path) -> bool:
    try:
        with path.open("rb") as f:
            head = f.read(4)
    except OSError:
        return False
    return head in {
        b"\xfe\xed\xfa\xce", b"\xce\xfa\xed\xfe",
        b"\xfe\xed\xfa\xcf", b"\xcf\xfa\xed\xfe",
        b"\xca\xfe\xba\xbe", b"\xbe\xba\xfe\xca",
    }


def is_pe(path: Path) -> bool:
    try:
        with path.open("rb") as f:
            head = f.read(0x40)
            if len(head) < 0x40 or head[:2] != b"MZ":
                return False
            off = int.from_bytes(head[0x3C:0x40], "little")
            f.seek(off)
            return f.read(4) == b"PE\0\0"
    except OSError:
        return False


def placeholder_home(matched: bytes) -> bool:
    """True for `/Users/foo/`-style example paths (never for a Windows or temp match)."""
    m = re.fullmatch(rb"(?:/home/|/Users/)([A-Za-z0-9._-]+)/", matched)
    return bool(m) and m.group(1).decode().lower() in PLACEHOLDER_USERS


def path_findings(root: Path, needles: list[str]) -> list[Finding]:
    """Find builder/private path strings in every regular file under `root`."""
    exact: list[tuple[str, bytes]] = []
    for n in needles:
        b = n.rstrip("/").encode("utf-8", "surrogateescape")
        if len(b) > 1:
            exact.append(("needle", b))
    found: list[Finding] = []
    for dirpath, _dirs, names in os.walk(root):
        for name in names:
            p = Path(dirpath) / name
            if p.is_symlink() or not p.is_file():
                continue
            try:
                data = p.read_bytes()
            except OSError:
                continue
            rel = p.relative_to(root).as_posix()
            for label, needle in exact:
                start = 0
                while True:
                    i = data.find(needle, start)
                    if i < 0:
                        break
                    found.append(Finding("path", rel, f"builder path ({label})", i))
                    start = i + len(needle)
            for label, rx in HOME_PATTERNS:
                for m in rx.finditer(data):
                    if placeholder_home(m.group(0)):
                        continue
                    found.append(Finding("path", rel, label, m.start()))
    return found


def macho_dependency_verdict(dep: str) -> tuple[bool, str]:
    """Classify one Mach-O load command path."""
    if dep.startswith(("/usr/lib/", "/System/Library/", "/System/")):
        return True, "system"
    if dep.startswith(("@rpath/", "@loader_path/", "@executable_path/")):
        return True, "payload"
    return False, "external"


def pe_dependency_verdict(dll: str, payload_dlls: set[str],
                          vc_runtime: str = "toolset") -> tuple[bool, str]:
    """Classify one PE import DLL name (case-insensitive)."""
    low = dll.lower()
    if low in payload_dlls:
        return True, "payload"
    if low in WINDOWS_SYSTEM_DLLS or low.startswith(WINDOWS_API_SET_PREFIX):
        return True, "system"
    if low in WINDOWS_VC_RUNTIME_DLLS:
        return vc_runtime != "forbid", "vc-runtime"
    return False, "external"


def payload_dlls(root: Path) -> set[str]:
    return {p.name.lower() for p in root.rglob("*")
            if p.is_file() and p.suffix.lower() in (".dll", ".exe")}


def _run(cmd: list[str]) -> str:
    done = subprocess.run(cmd, text=True, capture_output=True, timeout=120)
    if done.returncode != 0:
        raise RuntimeError(f"{cmd[0]} exited {done.returncode}")
    return done.stdout


def macho_dependencies(path: Path) -> list[tuple[str, bool, str]]:
    """Return (dependency, allowed, category) for every load command entry."""
    out = _run(["otool", "-L", str(path)])
    rows = []
    for i, line in enumerate(out.splitlines()):
        if i == 0:
            continue
        m = re.match(r"\s*(.+?)\s+\(compatibility version", line)
        if not m:
            continue
        dep = m.group(1)
        allowed, category = macho_dependency_verdict(dep)
        rows.append((dep, allowed, category))
    return rows


def parse_coff_imports(text: str) -> list[str]:
    """DLL names of the `Import {` / `DelayImport {` blocks of `llvm-readobj --coff-imports`.

    Only the `Name:` directly inside such a block is a DLL: a symbol is printed as
    `Symbol: name (hint)` or as a nested `Symbol { Name: ... }` block, and neither
    may be taken for a dependency."""
    seen: list[str] = []
    stack: list[str] = []
    for raw in text.splitlines():
        line = raw.strip()
        if line.endswith("{"):
            stack.append(line[:-1].strip())
            continue
        if line == "}":
            if stack:
                stack.pop()
            continue
        m = re.match(r"Name:\s*(\S+)", line)
        if m and len(stack) == 1 and stack[0] in ("Import", "DelayImport") \
                and m.group(1) not in seen:
            seen.append(m.group(1))
    return seen


def pe_imports(path: Path, readobj: str) -> list[str]:
    return parse_coff_imports(_run([readobj, "--coff-imports", str(path)]))


def dependency_findings(root: Path, platform: str, readobj: str | None,
                        vc_runtime: str = "forbid") -> tuple[list[Finding], list[str]]:
    """Return findings and the observed runtime-closure labels (safe to log)."""
    findings: list[Finding] = []
    closure: list[str] = []
    if platform == "macosx":
        if shutil.which("otool") is None:
            raise RuntimeError("otool is required for macOS dependency scanning")
        for p in sorted(root.rglob("*")):
            if not p.is_file() or p.is_symlink() or not is_macho(p):
                continue
            for dep, allowed, category in macho_dependencies(p):
                closure.append(category)
                if not allowed:
                    rel = p.relative_to(root).as_posix()
                    findings.append(Finding("dependency", rel, Path(dep).name or "external load"))
    elif platform == "windows":
        tool = readobj or shutil.which("llvm-readobj") or shutil.which("llvm-readobj.exe")
        if not tool or not Path(tool).is_file():
            raise RuntimeError("llvm-readobj is required for Windows dependency scanning")
        local = payload_dlls(root)
        for p in sorted(root.rglob("*")):
            if not p.is_file() or p.is_symlink() or p.suffix.lower() not in (".dll", ".exe"):
                continue
            if not is_pe(p):
                continue
            for dll in pe_imports(p, tool):
                allowed, category = pe_dependency_verdict(dll, local, vc_runtime)
                closure.append(category)
                if not allowed:
                    rel = p.relative_to(root).as_posix()
                    findings.append(Finding("dependency", rel, dll))
    return findings, sorted(set(closure))


def main(argv: list[str]) -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("payload", type=Path)
    ap.add_argument("--platform", required=True, choices=("linux", "macosx", "windows"))
    ap.add_argument("--needle", action="append", default=[])
    ap.add_argument("--readobj", default=None)
    ap.add_argument("--vc-runtime", choices=("forbid", "toolset", "declared"),
                    default="forbid")
    ap.add_argument("--json", action="store_true")
    args = ap.parse_args(argv)

    if not args.payload.is_dir():
        print(f"not a directory: {args.payload}", file=sys.stderr)
        return 2
    try:
        findings = path_findings(args.payload, args.needle)
        closure: list[str] = []
        if args.platform != "linux":
            dep_findings, closure = dependency_findings(args.payload, args.platform, args.readobj,
                                                     args.vc_runtime)
            findings.extend(dep_findings)
    except (RuntimeError, subprocess.SubprocessError) as exc:
        print(f"hygiene scanner could not run: {exc}", file=sys.stderr)
        return 2

    # Deterministic order, no duplicate reports.
    seen = set()
    unique: list[Finding] = []
    for f in findings:
        key = (f.kind, f.file, f.detail, f.offset)
        if key not in seen:
            seen.add(key)
            unique.append(f)
    result = {
        "payload": args.payload.name,
        "platform": args.platform,
        "clean": not unique,
        "findings": [asdict(f) for f in unique],
        "dependency_closure": closure,
    }
    if args.json:
        print(json.dumps(result, indent=2))
    else:
        for f in unique:
            where = f"{f.file}+{f.offset}" if f.offset is not None else f.file
            print(f"hygiene: {f.kind} {where}: {f.detail}")
        print(f"hygiene: {'clean' if not unique else str(len(unique)) + ' finding(s)'}"
              + (f"; closure: {', '.join(closure)}" if closure else ""))
    return 0 if not unique else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
