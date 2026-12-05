"""Portable gRPC probe installation, command aliases and bounded offline failures."""
import json
import os
from pathlib import Path
import socket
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

PKG = "grpc-health-probe"
PKG_FILE = "pkgs/g/grpc-health-probe.lua"
VERSION = "0.4.63"
COMMANDS = ("grpc_health_probe", PKG)


@pytest.mark.static
def test_metadata():
    meta = parse_xpkg(PKG_FILE)
    assert_required_fields(meta)
    assert_valid_spec(meta)
    assert_valid_type(meta)
    assert_no_typos(PKG_FILE)
    assert_valid_xvm_node_kinds(meta)
    assert_config_registers_package_name(meta)
    assert meta.name == PKG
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
    suffix = ".exe" if os.name == "nt" else ""
    shims = [root / "bin" / (command + suffix) for command in COMMANDS]
    namespace = under_test(PKG).split(":", 1)[0]
    directory = home / "data" / "xpkgs" / f"{namespace}-x-{PKG}" / version
    ok, out = XlingsClient.install(target)
    assert ok, out
    try:
        assert (directory / (COMMANDS[0] + suffix)).is_file(), "Missing probe payload"
        registry = json.loads((root / ".xlings.json").read_text(encoding="utf-8"))
        for command, shim in zip(COMMANDS, shims):
            assert shim.is_file(), f"Missing SubOS shim: {shim}"
            assert (registry.get("workspace") or {}).get(command), f"Missing registration: {command}"
        yield shims, target, version
    finally:
        ok, out = XlingsClient.remove(target)
        assert ok, out
        for shim in shims:
            assert not shim.exists() and not shim.is_symlink(), f"Uninstall left shim: {shim}"
        assert not directory.exists(), "Uninstall left payload"
        registry = json.loads((root / ".xlings.json").read_text(encoding="utf-8"))
        for command in COMMANDS:
            assert not (registry.get("workspace") or {}).get(command), f"Uninstall left registration: {command}"


@pytest.mark.lifecycle
def test_both_command_names_run(installed_cli):
    shims, _, version = installed_cli
    for shim in shims:
        result = subprocess.run(
            [str(shim), "-version"], capture_output=True, text=True, timeout=10,
        )
        assert result.returncode == 0, result.stderr
        assert version in result.stdout + result.stderr


@pytest.mark.verify
def test_unreachable_service_fails_with_bounded_deadline(installed_cli):
    shims, _, _ = installed_cli
    # Keep an ephemeral port reserved without listening: no external service,
    # fixed-port collision, or opportunity for another process to bind it.
    with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as reserved:
        reserved.bind(("127.0.0.1", 0))
        port = reserved.getsockname()[1]
        result = subprocess.run(
            [str(shims[0]), f"-addr=127.0.0.1:{port}",
             "-connect-timeout=150ms", "-rpc-timeout=150ms"],
            capture_output=True, text=True, timeout=5,
        )
    assert result.returncode == 2, result.stdout + result.stderr
    assert "failed to connect service" in result.stderr
    assert f"127.0.0.1:{port}" in result.stderr
