"""Official gofumpt CLI registration, isolation and offline Go formatting."""
import json
import os
from pathlib import Path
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

PKG = "gofumpt"
PKG_FILE = "pkgs/g/gofumpt.lua"
VERSION = "0.12.0"
SOURCE = "package demo\n\nfunc Sum(a,b int) int {\n\nreturn a+b\n}\n"
FORMATTED = "package demo\n\nfunc Sum(a, b int) int {\n\treturn a + b\n}\n"


@pytest.mark.static
def test_metadata():
    meta = parse_xpkg(PKG_FILE)
    assert_required_fields(meta)
    assert_valid_spec(meta)
    assert_valid_type(meta)
    assert_no_typos(PKG_FILE)
    assert_valid_xvm_node_kinds(meta)
    assert_config_registers_package_name(meta)
    assert meta.spec == "2"
    assert meta.name == PKG
    assert meta.programs == [PKG]
    assert set(meta.platforms) == {"linux", "macosx", "windows"}
    assert meta.has_installed and meta.has_install and meta.has_config and meta.has_uninstall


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


@pytest.mark.index
def test_index_registration():
    assert os.environ.get("XLINGS_HOME"), "Set an isolated XLINGS_HOME"
    assert_xim_add_succeeds(PKG_FILE)


@pytest.fixture(scope="module")
def installed_cli():
    assert os.environ.get("XLINGS_HOME"), "Set an isolated XLINGS_HOME"
    version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
    target = under_test(PKG, version)
    home = Path(xlings_home())
    subos = os.environ.get("XLINGS_TEST_SUBOS") or (
        "current" if (home / "subos" / "current" / "bin").is_dir() else "default"
    )
    root = home / "subos" / subos
    exe = "gofumpt.exe" if os.name == "nt" else PKG
    shim = root / "bin" / exe
    namespace = under_test(PKG).split(":", 1)[0]
    directory = home / "data" / "xpkgs" / f"{namespace}-x-{PKG}" / version
    ok, out = XlingsClient.install(target)
    assert ok, out
    try:
        assert shim.is_file(), f"Missing installed SubOS shim: {shim}"
        assert (directory / exe).is_file(), f"Missing executable payload: {directory / exe}"
        registry = json.loads((root / ".xlings.json").read_text(encoding="utf-8"))
        assert (registry.get("workspace") or {}).get(PKG), "Missing xvm registration"
        yield shim, directory / exe, target
    finally:
        ok, out = XlingsClient.remove(target)
        assert ok, out
        assert not shim.exists() and not shim.is_symlink(), "Uninstall left the shim"
        assert not directory.exists(), "Uninstall left the payload"
        registry = json.loads((root / ".xlings.json").read_text(encoding="utf-8"))
        assert not (registry.get("workspace") or {}).get(PKG), "Uninstall left registration"
        ok, out = XlingsClient.remove(target)
        assert ok, out


def format_source(shim, source, tmp_path):
    # Formatting stdin needs neither a Go toolchain nor network/project state.
    env = {**os.environ, "HOME": str(tmp_path), "XDG_CONFIG_HOME": str(tmp_path),
           "GOPROXY": "off", "GOTOOLCHAIN": "local"}
    result = subprocess.run(
        [str(shim)], input=source, capture_output=True, text=True,
        encoding="utf-8", cwd=tmp_path, env=env, timeout=15,
    )
    assert result.returncode == 0, result.stderr
    assert not result.stderr, result.stderr
    return result.stdout


@pytest.mark.lifecycle
def test_idempotent_install(installed_cli):
    shim, payload, target = installed_cli
    before = payload.stat()
    ok, out = XlingsClient.install(target)
    assert ok, out
    after = payload.stat()
    assert (after.st_size, after.st_mtime_ns) == (before.st_size, before.st_mtime_ns)
    result = subprocess.run(
        [str(shim), "--version"], capture_output=True, text=True, timeout=15,
    )
    assert result.returncode == 0, result.stderr
    assert os.environ.get("XLINGS_TEST_VERSION", VERSION) in result.stdout + result.stderr


@pytest.mark.verify
def test_offline_stdin_formatting_and_idempotence(installed_cli, tmp_path):
    shim, _, _ = installed_cli
    formatted = format_source(shim, SOURCE, tmp_path)
    assert formatted == FORMATTED
    assert format_source(shim, formatted, tmp_path) == formatted


@pytest.mark.verify
def test_invalid_go_is_rejected(installed_cli, tmp_path):
    shim, _, _ = installed_cli
    result = subprocess.run(
        [str(shim)], input="package demo\nfunc {\n", capture_output=True,
        text=True, encoding="utf-8", cwd=tmp_path, timeout=15,
    )
    assert result.returncode != 0
    assert not result.stdout
    assert "expected" in result.stderr
