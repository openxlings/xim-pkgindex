"""asciigraph release registration, isolation and real stdin-to-graph behavior."""
import os
from pathlib import Path
import re
import subprocess

import pytest

from tests.lib.assertions import (
    assert_config_registers_package_name,
    assert_no_bashrc_modification,
    assert_no_direct_path_modification,
    assert_no_direct_pkg_manager,
    assert_no_exec_xvm,
    assert_no_typos,
    assert_required_fields,
    assert_uses_new_api,
    assert_valid_spec,
    assert_valid_type,
    assert_valid_xvm_node_kinds,
    assert_xim_add_succeeds,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xlings_client import XlingsClient
from tests.lib.xpkg_parser import parse_xpkg
from tests.lib.xvm_client import XvmClient

PKG_FILE = "pkgs/a/asciigraph.lua"
VERSION = "0.10.0"


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


@pytest.mark.static
def test_metadata(meta):
    assert_required_fields(meta)
    assert_valid_spec(meta)
    assert_valid_type(meta)
    assert_no_typos(PKG_FILE)
    assert meta.spec == "2"
    assert meta.name == "asciigraph"
    assert meta.programs == ["asciigraph"]
    assert {"linux", "macosx", "windows"} <= meta.platforms.keys()
    assert meta.has_installed and meta.has_install and meta.has_config and meta.has_uninstall
    assert_config_registers_package_name(meta)
    assert_valid_xvm_node_kinds(meta)


@pytest.mark.isolation
@pytest.mark.parametrize("check", [
    assert_no_exec_xvm,
    assert_no_bashrc_modification,
    assert_no_direct_path_modification,
    assert_no_direct_pkg_manager,
    assert_uses_new_api,
])
def test_isolation(check):
    check(PKG_FILE)


@pytest.mark.isolation
def test_runtime_api_boundary(meta):
    assert set(meta.imports) <= {
        "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.system",
        "xim.libxpkg.xvm", "xim.pkgindex.payload",
    }
    assert not re.search(r"\b(?:path\.|is_host\(|os\.host\(|raise\()", meta.raw_content)


@pytest.mark.index
def test_index_registration():
    assert_xim_add_succeeds(PKG_FILE)


@pytest.fixture(scope="module")
def installed_cli():
    # CI's install smoke job removes the package before running these tests.
    # Always install the recipe under test, and never resolve a host PATH copy.
    package = under_test("asciigraph", VERSION)
    ok, out = XlingsClient.install(package)
    assert ok, out
    subos = os.environ.get("XLINGS_TEST_SUBOS", "current")
    shim = Path(xlings_home()) / "subos" / subos / "bin" / "asciigraph"
    if os.name == "nt":
        shim = shim.with_suffix(".exe")
    try:
        assert shim.is_file(), f"Missing installed SubOS shim: {shim}"
        yield shim
    finally:
        ok, out = XlingsClient.remove(package)
        assert ok, out
        assert not shim.exists(), f"Uninstall left a shim: {shim}"
        assert not XvmClient.is_registered("asciigraph")


@pytest.mark.lifecycle
def test_release_registration(installed_cli):
    info = XvmClient.info("asciigraph")
    assert info is not None
    assert info["version"].split(":")[-1] == VERSION


@pytest.mark.verify
def test_stdin_peak_graph(installed_cli):
    result = subprocess.run(
        [str(installed_cli), "-h", "4", "-p", "0", "-c", "offline peak"],
        input="0\n2\n4\n2\n0\n", capture_output=True,
        text=True, encoding="utf-8", timeout=15,
    )
    assert result.returncode == 0, result.stderr
    assert not result.stderr, result.stderr
    assert [line.rstrip() for line in result.stdout.splitlines()] == [
        "  4┤ ╭╮", "  3┤ ││", "  2┤╭╯╰╮", "  1┤│  │", "  0┼╯  ╰",
        "    offline peak",
    ]
