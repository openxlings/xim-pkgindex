"""Tests for libokrt and libokrt-dev: the standard library of openkal images, for programs that run and for builds."""
import re
from pathlib import Path

import pytest
from tests.lib.assertions import (
    assert_no_bashrc_modification, assert_no_direct_path_modification, assert_no_exec_xvm,
    assert_no_typos, assert_required_fields, assert_valid_spec, assert_valid_type,
    assert_xim_add_succeeds,
)
from tests.lib.xpkg_parser import parse_xpkg

pytestmark = pytest.mark.parametrize("recipe", ["pkgs/l/libokrt.lua", "pkgs/l/libokrt-dev.lua"])


@pytest.mark.static
def test_the_description_is_valid(recipe):
    meta = parse_xpkg(recipe)
    assert_required_fields(meta)
    assert_valid_spec(meta)
    assert_valid_type(meta)
    assert_no_typos(recipe)


@pytest.mark.static
def test_every_system_has_the_same_archive(recipe):
    text = Path(recipe).read_text(encoding="utf-8")
    tables = re.split(r"\n        (?:linux|macosx|windows) = \{\n", text)[1:]
    assert len(tables) == 3
    stated = [re.findall(r'\["([\d.]+)"\] = \{.*?GLOBAL = "([^"]+)".*?sha256 = "([0-9a-f]{64})"', t, re.S) for t in tables]
    assert stated[0] and stated[0] == stated[1] == stated[2]


@pytest.mark.isolation
def test_the_hooks_stay_within_the_package(recipe):
    assert_no_exec_xvm(recipe)
    assert_no_bashrc_modification(recipe)
    assert_no_direct_path_modification(recipe)


@pytest.mark.index
def test_xim_add(recipe):
    assert_xim_add_succeeds(recipe)
