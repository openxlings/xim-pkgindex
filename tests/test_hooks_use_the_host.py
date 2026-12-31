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


# The download is the client's: a held hook writes the package's own directory and finds the download only to read it
# (xpkg §3.8). One file is taken by `payload.place(name)`; an archive the client unpacks is the hook's own already.
CHANGES_THE_DOWNLOAD = re.compile(
    r"(?<![\w.])(?:fs\.(?:chmod|move|remove|write)|io\.writefile)\s*\(\s*(?:tostring\()?pkginfo\.install_file\(\)"
)
# Its payload is the download itself, on Windows alone.
KEEPS_THE_DOWNLOAD = {"pkgs/v/vs-buildtools.lua"}


def test_no_hook_changes_the_download_in_its_place():
    found = [
        name for recipe in sorted(REPO.glob("pkgs/*/*.lua"))
        if (name := recipe.relative_to(REPO).as_posix()) not in KEEPS_THE_DOWNLOAD
        and any(CHANGES_THE_DOWNLOAD.search(line) for line in recipe.read_text(encoding="utf-8").splitlines()
                if not line.lstrip().startswith("--"))
    ]
    assert not found, f"the download is not this hook's to change: payload.place(name) puts it in the install directory: {found}"


# Shared modules whose calls write for the person: a recipe that uses one says so, or what it writes is not kept.
FOR_THE_PERSON = ("xim.pkgindex.nvim_plugin", "xim.pkgindex.shortcut")


def test_a_recipe_that_writes_for_the_person_through_a_module_says_so():
    silent = [
        recipe.relative_to(REPO).as_posix() for recipe in sorted(REPO.glob("pkgs/*/*.lua"))
        if (text := recipe.read_text(encoding="utf-8")) and any(f'import("{module}")' in text for module in FOR_THE_PERSON)
        and "hook_access" not in text
    ]
    assert not silent, f'state hook_access = {{"user"}}: {silent}'
