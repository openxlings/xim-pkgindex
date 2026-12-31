"""ghz and ghz-web: isolated registration and offline input validation."""
import os
from pathlib import Path
import platform
import re
import subprocess
import sys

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

PKG_FILE = "pkgs/g/ghz.lua"
VERSION = "0.121.0"
PROGRAMS = ("ghz", "ghz-web")
# Upstream's Linux ARM64 archive has the x86_64 ghz-web.
HAS_WEB = not (sys.platform.startswith("linux") and platform.machine() in ("aarch64", "arm64"))
HERE = PROGRAMS if HAS_WEB else ("ghz",)
WEB = pytest.mark.skipif(not HAS_WEB, reason="upstream's Linux ARM64 archive has the x86_64 ghz-web")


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
    assert meta.name == "ghz"
    assert set(meta.programs) == {"ghz"}  # what is there on every system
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
def installed_tools():
    package = under_test("ghz", VERSION)
    ok, out = XlingsClient.install(package)
    assert ok, out
    base = Path(xlings_home()) / "subos"
    subos = os.environ.get("XLINGS_TEST_SUBOS")
    if not subos:
        subos = "current" if (base / "current").is_dir() else "default"
    suffix = ".exe" if os.name == "nt" else ""
    shims = {name: base / subos / "bin" / (name + suffix) for name in HERE}
    try:
        for shim in shims.values():
            assert shim.is_file(), f"Missing installed SubOS shim: {shim}"
        yield shims
    finally:
        ok, out = XlingsClient.remove(package)
        assert ok, out
        for name, shim in shims.items():
            assert not shim.exists(), f"Uninstall left a shim: {shim}"
            assert not XvmClient.is_registered(name)


def run_tool(shim, *args):
    return subprocess.run(
        [str(shim), *map(str, args)], capture_output=True,
        text=True, encoding="utf-8", timeout=15,
    )


@pytest.mark.lifecycle
@pytest.mark.parametrize("name", HERE)
def test_release_registration(installed_tools, name):
    info = XvmClient.info(name)
    assert info is not None
    assert info["version"].split(":")[-1] == VERSION


@pytest.mark.verify
@pytest.mark.parametrize("name,flag", [("ghz", "--version"), pytest.param("ghz-web", "-v", marks=WEB)])
def test_program_versions(installed_tools, name, flag):
    result = run_tool(installed_tools[name], flag)
    assert result.returncode == 0, result.stderr
    # Upstream's ghz-web binary embeds refs/tags/v0.121.0-beta in this stable release.
    assert VERSION in result.stdout + result.stderr


@pytest.mark.verify
def test_missing_proto_is_rejected_offline(installed_tools, tmp_path):
    missing = tmp_path / "missing.proto"
    result = run_tool(
        installed_tools["ghz"], "--insecure", "--call", "example.Greeter.SayHello",
        "--proto", missing, "localhost:1",
    )
    assert result.returncode != 0
    assert missing.name in result.stderr
    assert "open " in result.stderr.lower()


@WEB
@pytest.mark.verify
def test_web_rejects_invalid_json_before_starting(installed_tools, tmp_path):
    config = tmp_path / "invalid.json"
    config.write_text("{broken json\n", encoding="utf-8")
    result = run_tool(installed_tools["ghz-web"], "-config", config)
    assert result.returncode != 0
    assert "invalid character" in result.stdout + result.stderr
