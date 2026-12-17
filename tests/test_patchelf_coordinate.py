"""patchelf in a hook: resolved by its declared coordinate, run through system.run.

A client exports a build dependency's location (`XLINGS_BUILDDEP_<NAME>_PATH`)
around install() only, and before libxpkg 0.0.76 it gives config() no record of
build dependencies. There a name-only `pkginfo.build_dep("xim:patchelf")` reaches
the explicit dependency stores, which answer an exact version only, and returns
nil with a `dep_install_dir` error; the rewrite then happened only where the host
had a patchelf of its own (xim-pkgindex#2097). A coordinate with its version
resolves in every hook on every client the index serves. The sandbox a released
client gives a hook has no `os.exec`; `system.run` (libxpkg 0.0.68) is in every
client above the index floor.

`graphics.lua` has followed this since #2095; this file holds the recipes that
call patchelf to the same form.
"""

import re
from pathlib import Path

import pytest

REPO = Path(__file__).resolve().parent.parent
RECIPES = [
    REPO / "pkgs" / "g" / "graphics.lua",
    REPO / "pkgs" / "l" / "libglvnd.lua",
    REPO / "pkgs" / "n" / "nvidia-gl-host-link.lua",
]

pytestmark = pytest.mark.static


def _code(path: Path) -> str:
    # Comments name the old forms on purpose; only code lines are checked.
    return "\n".join(line for line in path.read_text(encoding="utf-8").splitlines()
                     if not line.lstrip().startswith("--"))


@pytest.mark.parametrize("recipe", RECIPES, ids=lambda p: p.stem)
def test_patchelf_is_one_declared_coordinate(recipe):
    code = _code(recipe)
    assert 'local PATCHELF = "xim:patchelf@0.18.0"' in code
    assert "build = { PATCHELF }" in code, "the tool must be a declared build dependency"


@pytest.mark.parametrize("recipe", RECIPES, ids=lambda p: p.stem)
def test_patchelf_is_resolved_with_its_version(recipe):
    code = _code(recipe)
    assert "pkginfo.build_dep(PATCHELF_NAME, PATCHELF_VERSION)" in code
    name_only = re.findall(r'build_dep\(\s*"(?:xim:)?patchelf"\s*\)', code)
    assert not name_only, f"name-only lookups return nil in config(): {name_only}"
    assert not re.search(r"pcall\(\s*pkginfo\.build_dep\s*,\s*\"(?:xim:)?patchelf\"\s*\)", code)


@pytest.mark.parametrize("recipe", RECIPES[1:], ids=lambda p: p.stem)
def test_patchelf_runs_through_system_run(recipe):
    code = _code(recipe)
    assert "os.exec(" not in code, "a released client's hook sandbox has no os.exec"
    for line in code.splitlines():
        if "patchelf" in line or "--print-rpath" in line or "readelf" in line:
            assert "os.iorun(" not in line, line.strip()


@pytest.mark.parametrize("recipe", RECIPES[1:], ids=lambda p: p.stem)
def test_the_fix_reaches_configured_scopes(recipe):
    """config() changed what it does: the entry's revision rises, or scopes that
    already configured the version never run it again."""
    text = recipe.read_text(encoding="utf-8")
    entry = {"libglvnd": '["1.7.0.1"]', "nvidia-gl-host-link": '["0.1.4"]'}[recipe.stem]
    start = text.index(entry + " = {")
    end = text.index("\n            [", start + 1)
    assert re.search(r"revision = [1-9]", text[start:end]), f"{entry} states no revision"
