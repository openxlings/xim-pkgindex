#!/usr/bin/env python3
"""Rewrite the build machine's directories in a payload, in place and without moving a byte.

    neutralize-build-paths.py <payload-dir> <needle> [<needle> ...]

A needle is a directory of the machine that builds (the source tree, the build
tree, the work directory, the xlings home, the user's home). Some programs
record them: `llvm-config --src-root` and `--obj-root` are strings in the
binary, a cmake file may cite the tree it was configured from. They mean
nothing on any other machine and they name this one.

Every occurrence of a needle, in any regular file, is replaced by a neutral
path of the SAME LENGTH, so no offset in an ELF file or a table moves: the
longest candidate that fits, left-padded with slashes (a run of slashes is one
slash to every path API). A needle too short for any candidate is replaced by
`/` and then `x`.

Run it AFTER scrub-builder-paths.py's first pass, never before: the scrub
re-points a program's PT_INTERP at the standard loader, and a same-length
rewrite of the loader's path would leave an interpreter that does not exist.
Then run the scrub again: it is the gate that fails if a needle remains.

Exit 0 with a count; 2 on usage.
"""
import os
import sys

CANDIDATES = [b"/usr/src/llvm-project", b"/usr/src", b"/src", b"/s"]


def neutral(n):
    for c in CANDIDATES:
        if len(c) <= n:
            return b"/" * (n - len(c)) + c
    return b"x" * n


def main(argv):
    if len(argv) < 3:
        print(__doc__, file=sys.stderr)
        return 2
    root = argv[1]
    needles = sorted({n.rstrip("/").encode() for n in argv[2:] if n.rstrip("/")}, key=len, reverse=True)
    needles = [n for n in needles if len(n) > 1]
    changed = 0
    for dirpath, _dirs, files in os.walk(root):
        for name in files:
            path = os.path.join(dirpath, name)
            if os.path.islink(path) or not os.path.isfile(path):
                continue
            with open(path, "rb") as f:
                data = f.read()
            new = data
            for n in needles:
                if n in new:
                    new = new.replace(n, neutral(len(n)))
            if new != data:
                mode = os.stat(path).st_mode
                with open(path, "wb") as f:
                    f.write(new)
                os.chmod(path, mode)
                changed += 1
    print(f"[neutralize] {changed} file(s) rewritten")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
