"""assh registration, isolation and offline YAML-to-SSH-config rendering."""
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

PKG_FILE = "pkgs/a/assh.lua"
VERSION = "2.17.4"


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
    assert meta.name == "assh"
    assert meta.programs == ["assh"]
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
        "xim.libxpkg.xvm", "xim.pkgindex.payload", "xim.pkgindex.winpath",
    }
    assert not re.search(r"\b(?:path\.|is_host\(|os\.host\(|raise\()", meta.raw_content)


@pytest.mark.index
def test_index_registration():
    assert_xim_add_succeeds(PKG_FILE)


@pytest.fixture(scope="module")
def installed_cli():
    package = under_test("assh", VERSION)
    ok, out = XlingsClient.install(package)
    assert ok, out
    home = Path(xlings_home())
    subos = os.environ.get("XLINGS_TEST_SUBOS", "current")
    shim = home / "subos" / subos / "bin" / ("assh.exe" if os.name == "nt" else "assh")
    namespace = package.split(":", 1)[0]
    payload = home / "data" / "xpkgs" / f"{namespace}-x-assh" / VERSION
    try:
        assert shim.is_file(), f"Missing installed SubOS shim: {shim}"
        for name in (shim.name, "LICENSE", "README.md"):
            assert (payload / name).is_file(), f"Missing installed payload: {name}"
        yield shim
    finally:
        ok, out = XlingsClient.remove(package)
        assert ok, out
        assert not shim.exists(), f"Uninstall left a shim: {shim}"
        assert not payload.exists(), f"Uninstall left the package payload: {payload}"
        assert not XvmClient.is_registered("assh")


@pytest.mark.lifecycle
def test_release_registration(installed_cli):
    info = XvmClient.info("assh")
    assert info is not None
    assert info["version"].split(":")[-1] == VERSION
    result = subprocess.run(
        [str(installed_cli), "--version"], capture_output=True,
        text=True, encoding="utf-8", timeout=15,
    )
    assert result.returncode == 0, result.stderr
    assert re.search(rf"\bassh version {re.escape(VERSION)}\b", result.stdout)


@pytest.mark.verify
def test_offline_ssh_config_rendering(installed_cli, tmp_path):
    # Never read or overwrite the user's SSH configuration, even in CI.
    home = tmp_path / "home"
    home.mkdir()
    config = home / "assh.yml"
    source = (
        "hosts:\n"
        "  offline-demo:\n"
        "    Hostname: 192.0.2.42\n"
        "    User: offline\n"
        "    Port: 2222\n"
    )
    config.write_text(source, encoding="utf-8")
    result = subprocess.run(
        [str(installed_cli), "--config", str(config), "config", "build",
         "--ignore-known-hosts", "--no-automatic-rewrite"],
        env={**os.environ, "HOME": str(home), "USERPROFILE": str(home)},
        cwd=home, capture_output=True, text=True, encoding="utf-8", timeout=15,
    )
    assert result.returncode == 0, result.stderr
    assert re.search(r"^Host offline-demo\s*$", result.stdout, re.MULTILINE)
    # assh preserves the real HostName as a comment; its ProxyCommand routes it.
    assert re.search(r"^\s*# HostName: 192\.0\.2\.42\s*$", result.stdout, re.MULTILINE)
    assert re.search(r"^\s*User offline\s*$", result.stdout, re.MULTILINE)
    assert re.search(r"^\s*Port 2222\s*$", result.stdout, re.MULTILINE)
    assert config.read_text(encoding="utf-8") == source
    assert not (home / ".ssh").exists()
