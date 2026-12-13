#!/usr/bin/env python3
"""Keep the build machine out of a payload before it is packaged.

    scrub-builder-paths.py <payload-dir> <needle> [<needle> ...]

A needle is a directory of the machine that builds: the xlings home, the work
tree, the user's home. The build links with an rpath into that home so the tools
it just linked can run, and then rewrites the rpath to `$ORIGIN`; what that
leaves behind in the files is what this removes:

  * a program's PT_INTERP naming the build home's loader becomes the standard
    loader path of its architecture (an install rewrites it to the managed
    glibc, as it does for every upstream binary);
  * a string in .dynstr that nothing refers to any more (the old rpath, which
    patchelf blanks with X and the remainder of which stays) is overwritten with
    NULs, in place, so no offset moves.

Then every file of the payload is read for the needles. Any that remains is
printed and the exit status is 1: a payload that names the machine it was built
on does not get packaged. Exit 0: clean; 1: a needle remains; 2: usage.
"""
import os
import struct
import subprocess
import sys

INTERP = {0x3E: "/lib64/ld-linux-x86-64.so.2", 0xB7: "/lib/ld-linux-aarch64.so.1"}
STRING_TAGS = {1, 14, 15, 29, 0x7FFFFFFD, 0x7FFFFFFF}  # NEEDED SONAME RPATH RUNPATH AUXILIARY FILTER


def is_elf64le(data):
    return data[:4] == b"\x7fELF" and data[4] == 2 and data[5] == 1


def sections(data):
    shoff, = struct.unpack_from("<Q", data, 0x28)
    shentsize, shnum = struct.unpack_from("<HH", data, 0x3A)
    if not shoff or not shnum:
        return []
    out = []
    for i in range(shnum):
        name, kind, flags, addr, off, size, link, info, align, entsize = struct.unpack_from(
            "<IIQQQQIIQQ", data, shoff + i * shentsize)
        out.append({"type": kind, "off": off, "size": size, "link": link})
    return out


def interp_of(path):
    r = subprocess.run(["patchelf", "--print-interpreter", path], capture_output=True, text=True)
    return r.stdout.strip() if r.returncode == 0 else ""


def scrub_dynstr(path, needles):
    """Zero the .dynstr strings that name a needle and that no dynamic entry uses."""
    with open(path, "rb") as f:
        data = bytearray(f.read())
    if not is_elf64le(data):
        return 0
    secs = sections(data)
    dyn = next((s for s in secs if s["type"] == 6), None)  # SHT_DYNAMIC
    if dyn is None:
        return 0
    strtab = secs[dyn["link"]]
    used = set()
    for i in range(dyn["size"] // 16):
        tag, val = struct.unpack_from("<qQ", data, dyn["off"] + 16 * i)
        if tag == 0:
            break
        if tag in STRING_TAGS:
            used.add(val)
    start, end = strtab["off"], strtab["off"] + strtab["size"]
    changed = 0
    pos = start
    while pos < end:
        nul = data.find(b"\0", pos, end)
        if nul < 0:
            nul = end
        s = bytes(data[pos:nul])
        if s and (pos - start) not in used and any(n in s for n in needles):
            data[pos:nul] = b"\0" * (nul - pos)
            changed += 1
        pos = nul + 1
    if changed:
        with open(path, "wb") as f:
            f.write(data)
    return changed


def main(argv):
    if len(argv) < 3:
        print(__doc__, file=sys.stderr)
        return 2
    root = argv[1]
    needles = [n.encode() for n in argv[2:] if n and n != "/"]
    files = []
    for d, _, names in os.walk(root):
        for n in names:
            p = os.path.join(d, n)
            if not os.path.islink(p):
                files.append(p)
    for p in files:
        with open(p, "rb") as f:
            head = f.read(20)
        if head[:4] != b"\x7fELF" or len(head) < 20:
            continue
        machine, = struct.unpack_from("<H", head, 18)
        interp = interp_of(p)
        if interp and any(n in interp.encode() for n in needles):
            subprocess.run(["patchelf", "--set-interpreter", INTERP[machine], p], check=True)
            print(f"[scrub] {os.path.relpath(p, root)}: interpreter -> {INTERP[machine]}")
        n = scrub_dynstr(p, needles)
        if n:
            print(f"[scrub] {os.path.relpath(p, root)}: {n} unreferenced string(s) in .dynstr cleared")
    bad = 0
    for p in files:
        with open(p, "rb") as f:
            data = f.read()
        for n in needles:
            i = data.find(n)
            if i >= 0:
                print(f"[scrub] STILL NAMES {n.decode()} at {os.path.relpath(p, root)}+{i}: {data[i:i + 80].split(chr(0).encode())[0].decode(errors='replace')}")
                bad += 1
                break
    if bad:
        print(f"[scrub] {bad} file(s) still name the build machine", file=sys.stderr)
        return 1
    print("[scrub] no file names the build machine")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
