"""openkal-devkit: the kit of packages that is enough to write, build, run and pack a C++23 program for openkal."""
import re
from pathlib import Path

import pytest

from tests.lib.assertions import (
    assert_no_bashrc_modification, assert_no_direct_path_modification, assert_no_exec_xvm,
    assert_no_typos, assert_required_fields, assert_valid_spec, assert_valid_type,
    assert_xim_add_succeeds,
)
from tests.lib.xpkg_parser import parse_xpkg

RECIPE = "pkgs/o/openkal-devkit.lua"
ROOT = Path(__file__).resolve().parents[2]

def _names():
    text = (ROOT / RECIPE).read_text(encoding="utf-8")
    block = re.search(r"^ {16}runtime = \{\n(.*?)^ {16}\},$", text, re.M | re.S).group(1)
    return [(name.removeprefix("xim:"), version) for name, version in re.findall(r'"([^"@]+)(?:@([^"]+))?"', block)]


def _recipe(name):
    return ROOT / "pkgs" / name[0] / f"{name}.lua"


@pytest.mark.static
def test_the_description_is_valid():
    meta = parse_xpkg(RECIPE)
    assert_required_fields(meta)
    assert_valid_spec(meta)
    assert_valid_type(meta)
    assert_no_typos(RECIPE)


@pytest.mark.static
def test_the_kit_holds_no_files():
    text = (ROOT / RECIPE).read_text(encoding="utf-8")
    assert not re.search(r"\b(url|sha256|source)\s*=", text)


@pytest.mark.static
def test_every_system_has_the_same_list():
    text = (ROOT / RECIPE).read_text(encoding="utf-8")
    for system in ("linux", "macosx", "windows"):
        assert f'        {system} = {{ inherits = "openkal" }},\n' in text, system


@pytest.mark.static
def test_every_package_of_the_list_is_in_the_index():
    for name, version in _names():
        recipe = _recipe(name)
        assert recipe.is_file(), name
        if version:
            assert f'["{version}"]' in recipe.read_text(encoding="utf-8"), f"{name}@{version}"


@pytest.mark.static
def test_what_fits_together_is_stated_at_a_version():
    """mcpp's openkal platform asks for these by version: one that follows the index is another than it asks for as soon as
    the index has a newer one, and is then fetched besides, or not at all where there is no network."""
    versions = dict(_names())
    for name in ("llvm", "okld", "okprof", "libokrt-dev", "mcpp"):
        assert versions[name], name
    assert versions["okld"] == versions["okprof"]


@pytest.mark.static
def test_every_package_of_the_list_is_there_for_openkal():
    """A system that starts images itself installs from `xpm.openkal` alone."""
    for name, _ in _names():
        assert re.search(r"^        openkal = ", _recipe(name).read_text(encoding="utf-8"), re.M), name


@pytest.mark.isolation
def test_the_hooks_stay_within_the_package():
    assert_no_exec_xvm(RECIPE)
    assert_no_bashrc_modification(RECIPE)
    assert_no_direct_path_modification(RECIPE)


@pytest.mark.index
def test_xim_add():
    assert_xim_add_succeeds(RECIPE)
