"""A hook changes a file's mode and opens an archive through the host.

`fs.chmod` and `fs.extract` do in the client what a started `chmod`, `tar` or
`unzip` would do: they work on a system that has none of these programs, they
answer alike on every system, and a value reaches them as it is, not as a shell
reads it. Every client this index serves has both (index-compat.json).

`xpkg-migrate --programs` of libxpkg rewrites the plain forms.
"""

import re
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent

START = re.compile(
    r"(?<![\w.])(?:system\.(?:exec|run|run_in_script)|os\.(?:exec|execute|iorun)|io\.popen)"
    r"\s*[(,][^\n]{0,60}?(?:\"|'|\[\[)\s*(chmod|tar|unzip)\s"
)

# What the host has no call for, by recipe: a new archive written.
ALLOWED = {"pkgs/m/musl-cross-make.lua": {"tar"}}


def starts(text):
    """The programs named at the start of a command, comments apart."""
    for line in text.splitlines():
        if not line.lstrip().startswith("--"):
            yield from (match.group(1) for match in START.finditer(line))


def test_no_hook_starts_a_program_for_what_the_host_does():
    found = {}
    for recipe in sorted([*REPO.glob("pkgs/*/*.lua"), *REPO.glob("libs/*.lua")]):
        name = recipe.relative_to(REPO).as_posix()
        if left := set(starts(recipe.read_text(encoding="utf-8"))) - ALLOWED.get(name, set()):
            found[name] = sorted(left)
    assert not found, (
        "a hook starts a program for what the host does: write fs.chmod(path, mode) or "
        f"fs.extract(archive, dir [, {{ strip = n }}]): {found}"
    )


def test_a_start_is_told_from_what_only_names_a_program():
    assert list(starts("""system.exec(string.format('chmod +x "%s"', file))""")) == ["chmod"]
    assert list(starts("""local ok = pcall(system.exec, string.format('unzip -q "%s"', a))""")) == ["unzip"]
    assert list(starts("""    os.exec("tar -xzf " .. archive)""")) == ["tar"]
    assert not list(starts("""-- system.exec("tar -xzf x")"""))
    assert not list(starts("""log.info("tar is not needed here")"""))
