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
def test_the_library_is_stated_once(recipe):
    """It is openkal's on every system, so a system that takes images alone has it as the others do."""
    text = Path(recipe).read_text(encoding="utf-8")
    for system in ("linux", "macosx", "windows"):
        assert f'        {system} = {{ inherits = "openkal" }},\n' in text, system
    table = text[text.index("\n        openkal = {"):text.index("\n        linux = ")]
    entries = re.findall(r'\["([\d.]+)"\] = \{\n.*?GLOBAL = "([^"]+)".*?sha256 = (.*?),\n            \},', table, re.S)
    assert entries
    for version, url, digests in entries:
        assert f"/{version}/" in url
        # One archive for both architectures: the same digest under each (tools/xpkg_arch.py, K1).
        assert len(set(re.findall(r"[0-9a-f]{64}", digests))) == 1, version


@pytest.mark.isolation
def test_the_hooks_stay_within_the_package(recipe):
    assert_no_exec_xvm(recipe)
    assert_no_bashrc_modification(recipe)
    assert_no_direct_path_modification(recipe)


@pytest.mark.index
def test_xim_add(recipe):
    assert_xim_add_succeeds(recipe)
