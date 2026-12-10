"""`ci = { install = false, why = "..." }`: a recipe the install test does not install.

Some recipes do what a hosted runner cannot take (wsl-ubuntu: `wsl --install`
enables a Windows feature, an administrator's step and a reboot). They state it
in the recipe, with the reason; the install test (posix-test.sh,
windows-test.ps1) and the edited recipes' tests register them and do not
install them, and say why. The static and isolation suites still read them.
"""
from pathlib import Path

import pytest

from tests.lib.xpkg_parser import ci_install, parse_xpkg

pytestmark = pytest.mark.static
ROOT = Path(__file__).resolve().parents[1]


def test_a_recipe_that_is_not_installed_in_ci_says_why():
    unexplained = []
    for recipe in sorted(ROOT.glob("pkgs/**/*.lua")):
        meta = parse_xpkg(str(recipe))
        if not meta.ci_install and not meta.ci_why.strip():
            unexplained.append(str(recipe.relative_to(ROOT)))
    assert not unexplained, f"ci.install = false without `why`: {unexplained}"


def test_the_declaration_is_read_from_the_ci_table_not_a_comment():
    assert ci_install('package = {\n    ci = { install = false, why = "a reboot" },\n}') == (False, "a reboot")
    assert ci_install('package = {\n    ci = {\n        mirror = true,\n        install = false,\n'
                      '        why = "needs { an administrator }",\n    },\n}') == (False, "needs { an administrator }")
    assert ci_install('-- ci = { install = false, why = "x" }\npackage = { ci = { mirror = true } }') == (True, "")
    assert ci_install('package = {\n    ci = { mirror = true },\n}') == (True, "")
    assert ci_install('package = {}') == (True, "")


def test_wsl_ubuntu_is_not_installed_in_ci_and_says_why():
    meta = parse_xpkg("pkgs/w/wsl-ubuntu.lua")
    assert meta.ci_install is False
    assert "administrator" in meta.ci_why
