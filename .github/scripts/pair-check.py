#!/usr/bin/env python3
"""The two programs a system is made with, used together: the xlings and the luban this index gives a new machine.

    pair-check.py [--edition tiny] [--summary FILE]

Each has its own tests, and each passed while the command one of them named did not exist in the other
(openxlings/xlings#820). Here a system is made, entered, installed in, upgraded, taken back and removed by the
programs in PATH, and every command either of them suggests on the way is carried out as it is written: one that
is no command, or names an option there is none of, fails the check. The home it uses is HOME's; nothing of it is
left out of use, so it is a home of its own.

Exit codes: 0 all of it held, 1 something did not, 3 a program is missing.
"""
import argparse
import os
import pathlib
import re
import shutil
import subprocess
import sys

NAME = "pair"
# A command as either writes it: behind the words that say what it is for (`: xlings install jq`), behind an arrow, or
# on a row of its own. What stands behind two spaces is its explanation.
SUGGESTED = re.compile(r"(?:^\s*(?:▸|➤|→|›|>|\$)?\s*|:\s+|\s{2,})((?:xlings|luban) [a-z][^\n]*)")
USAGE = re.compile(r"unknown (?:option|command)|there is no `|no such (?:option|command)|unexpected argument|a subcommand is required", re.I)
# Not carried out: one with a place to fill in, one that waits for a person or starts a session, the help itself, and
# one that would replace the programs under test.
LEFT = re.compile(r"<[^>]+>|\[[^\]]+\]|\.\.\.|--help|\bhelp\b|self (?:update|uninstall)|\buse\b|\bdoctor\b|^luban (?:enter|run|admin|attach)\b[^-]*$")

# What an xlings of before the version named does not do, or does wrongly: told, and not a failure of this index.
BEFORE = {"and the list says so": "2026.12.31.1", "luban boot": "2026.12.31.1"}


def number(version):
    return tuple(int(n) for n in re.findall(r"\d+", version))


class Check:
    def __init__(self):
        self.rows, self.failed, self.suggested, self.xlings = [], 0, {}, ""

    def note(self, held, what, detail=""):
        since = next((v for known, v in BEFORE.items() if known in what), None)
        if not held and since and number(self.xlings) < number(since):
            print(f"known  {what} (xlings {since} does)", flush=True)
            return
        self.rows.append((held, what, detail))
        self.failed += 0 if held else 1
        print(("ok    " if held else "FAIL  ") + what + (f"\n{detail}" if detail and not held else ""), flush=True)

    def run(self, words, within=900):
        env = {k: v for k, v in os.environ.items() if not k.startswith("XLINGS_") or k in ("XLINGS_HOME", "XLINGS_NON_INTERACTIVE")}
        env["NO_COLOR"] = "1"
        try:
            ended = subprocess.run(words, env=env, stdin=subprocess.DEVNULL, capture_output=True, text=True, errors="replace", timeout=within)
        except subprocess.TimeoutExpired:
            return 124, f"no end after {within} s"
        said = ended.stdout + ended.stderr
        # Said inside the system, it is meant for there; a row that names packages begins with their mark.
        inside = words[: words.index("--") + 1] if words[:2] == ["luban", "enter"] and "--" in words else []
        for line in said.splitlines():
            found = SUGGESTED.search(line)
            if found and not line.lstrip().startswith("◆"):
                command = re.split(r"\s{2,}", found.group(1).strip().rstrip("."))[0]
                self.suggested.setdefault(command, (inside, " ".join(words)))
        return ended.returncode, said

    def expect(self, what, words, status=0, says=None, within=900):
        got, said = self.run(words, within)
        held = got == status and (says is None or re.search(says, said) is not None)
        wanted = "" if says is None else f" and says /{says}/"
        self.note(held, what, f"  $ {' '.join(words)}\n  ended with {got}; expected {status}{wanted}\n" + "\n".join("  | " + l for l in said.splitlines()[-25:]))
        return said


def main():
    ask = argparse.ArgumentParser()
    ask.add_argument("--edition", default="tiny")
    ask.add_argument("--summary", type=pathlib.Path)
    asked = ask.parse_args()
    for program in ("xlings", "luban"):
        if not shutil.which(program):
            print(f"pair-check: {program} is not in PATH", file=sys.stderr)
            return 3
    c = Check()
    inside = ["luban", "enter", NAME, "--"]
    versions = [c.run([p, "--version"])[1].strip().splitlines()[0] for p in ("xlings", "luban")]
    c.xlings = versions[0].split()[-1]
    print(", ".join(versions))

    c.expect("a system is made", ["luban", "new", NAME, "--edition", asked.edition, "-y"], within=1800)
    c.expect("it is entered", inside + ["/bin/sh", "-c", "cat /etc/os-release"], says="ID=luban")
    c.expect("its xlings is this one", inside + ["xlings", "--version"], says=re.escape(versions[0].split()[-1]))
    c.expect("a package is installed in it", inside + ["xlings", "install", "jq", "-y"])
    c.expect("and runs there", inside + ["jq", "--version"], says="jq")
    c.expect("one is installed from outside", ["luban", "enter", NAME, "--", "xlings", "install", "fd", "-y"])
    c.expect("and is listed inside", inside + ["xlings", "list"], says="fd")
    c.expect("its generations are listed", ["luban", "history", NAME])
    c.expect("it goes back by one", ["luban", "rollback", NAME])
    c.expect("what came last is not in effect", inside + ["/bin/sh", "-c", "command -v jq && ! command -v fd"], says="jq")
    c.expect("and the list says so", inside + ["xlings", "list"], says="not in effect")
    c.expect("a package is removed", inside + ["xlings", "remove", "jq", "-y"])
    c.expect("an upgrade is asked about", ["luban", "upgrade", NAME, "--dry-run"])
    c.expect("its state is said", ["luban", "status", NAME])
    c.expect("both lists name it", ["luban", "ls"], says=NAME)
    # What each says to a person who takes the other's words.
    for words in (["xlings", "subos", "rollback", NAME], ["xlings", "subos", "new", "other", "--rootfs"], ["xlings", "subos", "export", NAME, "x.tar.gz"],
                  ["xlings", "subos", "boot", NAME], ["xlings", "list", "--subos", NAME], ["xlings", "subos", "info", NAME], ["luban", "list"], ["luban", "install", "jq"]):
        c.run(words)

    for command, (there, by) in list(c.suggested.items()):
        if LEFT.search(command):
            continue
        # One that asks first is a command there is: nobody is here to answer it.
        status, said = c.run(there + command.split(), 600)
        c.note(not USAGE.search(said) and (status != 2 or "confirm" in said), f"suggested by `{by}`: {command}",
               f"  ended with {status}\n" + "\n".join("  | " + l for l in said.splitlines()[-12:]))
    c.expect("the system is removed", ["luban", "rm", NAME, "-y"])
    c.expect("and is gone", ["luban", "ls"], says=rf"^(?![\s\S]*\b{NAME}\b)")

    if asked.summary:
        with asked.summary.open("a", encoding="utf-8") as to:
            to.write(f"### {', '.join(versions)}\n\n" + "".join(f"- {'ok' if held else '**failed**'}: {what}\n" for held, what, _ in c.rows))
    print(f"{len(c.rows) - c.failed} held, {c.failed} did not")
    return 1 if c.failed else 0


if __name__ == "__main__":
    sys.exit(main())
