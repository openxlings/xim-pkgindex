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
call patchelf to the same form. libglvnd and nvidia-gl-host-link call none since
the host driver is served by the runtime loader's cache
(tests/test_host_driver_cache.py).
"""

import re
from pathlib import Path

import pytest

REPO = Path(__file__).resolve().parent.parent
RECIPES = [
    REPO / "pkgs" / "g" / "graphics.lua",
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
