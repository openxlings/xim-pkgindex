"""sibprogrammer/xq registration, isolation, formatting and content extraction."""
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

PKG_FILE = "pkgs/x/xq.lua"
VERSION = "1.5.1"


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
    assert meta.name == "xq"
    assert meta.programs == ["xq"]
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
    package = under_test("xq", VERSION)
    ok, out = XlingsClient.install(package)
    assert ok, out
    home = Path(xlings_home())
    subos = os.environ.get("XLINGS_TEST_SUBOS", "current")
    executable = "xq.exe" if os.name == "nt" else "xq"
    shim = home / "subos" / subos / "bin" / executable
    namespace = package.split(":", 1)[0]
    payload = home / "data" / "xpkgs" / f"{namespace}-x-xq" / VERSION
    try:
        assert shim.is_file(), f"Missing installed SubOS shim: {shim}"
        for name in (executable, "LICENSE", "README.md"):
            assert (payload / name).is_file(), f"Missing payload: {payload / name}"
        yield shim
    finally:
        ok, out = XlingsClient.remove(package)
        assert ok, out
        assert not shim.exists(), f"Uninstall left a shim: {shim}"
        assert not payload.exists(), f"Uninstall left payload: {payload}"
        assert not XvmClient.is_registered("xq")


def run_xq(cli, source, *args):
    result = subprocess.run(
        [str(cli), "--no-color", "--no-pager", *args],
        input=source, capture_output=True, text=True, encoding="utf-8", timeout=15,
    )
    assert result.returncode == 0, result.stderr
    assert not result.stderr, result.stderr
    return result.stdout


@pytest.mark.lifecycle
def test_release_registration(installed_cli):
    info = XvmClient.info("xq")
    assert info is not None
    assert info["version"].split(":")[-1] == VERSION


@pytest.mark.verify
def test_xml_formatting(installed_cli):
    result = run_xq(installed_cli, "<root><item>one</item><item>two</item></root>")
    assert result.splitlines() == [
        "<root>", "  <item>one</item>", "  <item>two</item>", "</root>",
    ]


@pytest.mark.verify
def test_xpath_attribute_extraction(installed_cli):
    result = run_xq(
        installed_cli, '<users><user status="active">Ada</user><user status="idle">Lin</user></users>',
        "-x", "/users/user/@status",
    )
    assert result.splitlines() == ["active", "idle"]


@pytest.mark.verify
def test_css_content_extraction(installed_cli):
    result = run_xq(
        installed_cli, '<html><body><p class="selected">hello</p><p>ignored</p></body></html>',
        "-q", "body > p.selected",
    )
    assert result.strip() == "hello"
