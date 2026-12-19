"""A registered program version has one owner (docs/10, "Programs, versions and flavors").

xvm keys a registration by its program name and version, and refuses a second package that
registers the same pair (`xvm-ownership-conflict`) when the user installs it. This check finds
the pair before a user does: over the recipes that declare `programs`, a program name and version
that two recipes register on one platform and architecture is reported.

What it reads, and what it does not:
- the declared `programs` of a recipe, and the version keys of each platform with the
  architectures each entry states (a per-architecture table, a per-architecture checksum, else
  the package's `archs`);
- an entry with no artifact of its own whose `deps` choose another package (an aggregate entry,
  `xim:gcc` on Windows) registers nothing, and is skipped;
- a recipe that registers under a flavor (`flavor = ...`, xpkg §7.2) qualifies the version, and
  is left out: its versions are `<version>-<flavor>`, apart from every unflavored line;
- a version a recipe maps in code (mingw-w64 registers `gcc` 15.1.0 for its 13.0.0) is not seen.
"""
import collections
import glob
import os
import re

import pytest

from tests.lib.platform_utils import project_root
from tests.lib.xpkg_parser import parse_xpkg

pytestmark = pytest.mark.static

PLATFORMS = ("linux", "macosx", "windows")
ARCHS = ("x86_64", "aarch64", "riscv64", "loongarch64", "x86", "arm")
DEFAULT_ARCH = {"macosx": "aarch64", "windows": "x86_64"}


def _code(text):
    return re.sub(r"--[^\n]*", "", text)


def _table(text, start):
    """The text of the `{ ... }` that opens at `start`, braces balanced."""
    depth = 0
    for i in range(start, len(text)):
        if text[i] == "{":
            depth += 1
        elif text[i] == "}":
            depth -= 1
            if depth == 0:
                return text[start:i + 1]
    return text[start:]


def _entries(code, platform):
    """version -> entry text of `xpm.<platform>`, aliases and non-version keys left out."""
    xpm = re.search(r"\bxpm\s*=\s*\{", code)
    if not xpm:
        return {}
    body = _table(code, xpm.end() - 1)
    head = re.search(rf"[\s{{,]{platform}\s*=\s*\{{", body)
    if not head:
        return {}
    table = _table(body, head.end() - 1)
    out = {}
    for m in re.finditer(r'\[\s*"([^"]+)"\s*\]\s*=\s*\{', table):
        entry = _table(table, m.end() - 1)
        if re.search(r"\bref\s*=", entry) and "url" not in entry:
            continue
        out[m.group(1)] = entry
    return out


def _archs(entry, package_archs, platform):
    stated = {a for a in ARCHS if re.search(rf"\b{a}\s*=\s*[\"{{]", entry)}
    if stated:
        return stated
    if platform in DEFAULT_ARCH:
        return {DEFAULT_ARCH[platform]}
    return set(package_archs) or {"x86_64"}


def _aggregate(entry):
    """An entry with no artifact of its own that chooses another package by deps."""
    return "deps" in entry and "url" not in entry and "sha256" not in entry


def recipes():
    return sorted(glob.glob(os.path.join(project_root(), "pkgs", "**", "*.lua"), recursive=True))


def registrations(paths):
    owners = collections.defaultdict(set)
    for path in paths:
        meta = parse_xpkg(path)
        if meta.is_ref or not meta.programs:
            continue
        code = _code(meta.raw_content)
        if re.search(r"\bflavor\s*=\s*\S", code):
            continue
        archs_field = re.search(r"\barchs\s*=\s*\{([^}]*)\}", code)
        package_archs = re.findall(r'"([^"]+)"', archs_field.group(1)) if archs_field else []
        for platform in PLATFORMS:
            for version, entry in _entries(code, platform).items():
                if _aggregate(entry):
                    continue
                for arch in _archs(entry, package_archs, platform):
                    for program in meta.programs:
                        owners[(platform, arch, program, version)].add(meta.name or os.path.basename(path))
    return owners


def clashes(paths):
    return {key: sorted(names) for key, names in registrations(paths).items() if len(names) > 1}


def test_the_index_is_read():
    """The pairs the check compares exist: gcc's own GCC group, Arm's on Windows on ARM64."""
    owners = registrations(recipes())
    assert owners[("linux", "x86_64", "gcc", "16.2.0")] == {"gcc"}
    assert owners[("windows", "aarch64", "gcc", "17.0.0-2026.12.19")] == {"arm-mingw-gcc"}
    assert ("windows", "x86_64", "gcc", "16.2.0") not in owners or owners[("windows", "x86_64", "gcc", "16.2.0")] == {"mingw-gcc"}


def test_two_recipes_of_one_program_version_are_found(tmp_path):
    recipe = """package = {{ name = "{name}", archs = {{"x86_64"}}, programs = {{ "cc" }},
    xpm = {{ linux = {{ ["1.0.0"] = {{ url = "u", sha256 = {{ x86_64 = "h" }} }} }} }} }}
"""
    for name in ("one", "two"):
        (tmp_path / f"{name}.lua").write_text(recipe.format(name=name))
    assert clashes(sorted(str(p) for p in tmp_path.glob("*.lua"))) == {("linux", "x86_64", "cc", "1.0.0"): ["one", "two"]}


def test_a_program_version_has_one_owner():
    clashes_ = clashes(recipes())
    lines = [f"{p}-{a} {prog} {ver}: {', '.join(names)}" for (p, a, prog, ver), names in sorted(clashes_.items())]
    assert not clashes_, "registered by two recipes (xvm refuses the second):\n" + "\n".join(lines)
