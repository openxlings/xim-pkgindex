"""Arkade's isolated lifecycle and offline developer-tool catalog search."""
import json
import os
from pathlib import Path
import shutil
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
from tests.lib.platform_utils import project_root, under_test
from tests.lib.xlings_client import XlingsClient
from tests.lib.xpkg_parser import parse_xpkg
from tests.lib.xvm_client import XvmClient

PKG = "arkade"
PKG_FILE = "pkgs/a/arkade.lua"
VERSION = "0.12.1"


@pytest.mark.static
def test_metadata():
    meta = parse_xpkg(PKG_FILE)
    assert_required_fields(meta)
    assert_valid_spec(meta)
    assert_valid_type(meta)
    assert_no_typos(PKG_FILE)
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


@pytest.fixture(scope="module")
def isolated_home(tmp_path_factory):
    home = tmp_path_factory.mktemp("arkade-xlings-home")
    executable = shutil.which("xlings")
    assert executable, "xlings is required for native package verification"
    suffix = ".exe" if os.name == "nt" else ""
    (home / "bin").mkdir()
    shutil.copy2(executable, home / "bin" / ("xlings" + suffix))
    # Seed from the checkout rather than downloading unrelated remote indexes.
    shutil.copytree(
        Path(project_root()) / "pkgs", home / "data" / "xim-pkgindex" / "pkgs",
        ignore=shutil.ignore_patterns("arkade.lua"),
    )
    bindir = home / "subos" / "default" / "bin"
    with pytest.MonkeyPatch.context() as patch:
        for key in list(os.environ):
            if key.startswith(("XLINGS_", "XVM_", "XIM_")):
                patch.delenv(key)
        patch.setenv("XLINGS_HOME", str(home))
        patch.setenv("XLINGS_TEST_SUBOS", "default")
        patch.setenv("XLINGS_ACTIVE_SUBOS", "default")
        patch.setenv("XLINGS_BIN", str(bindir))
        patch.setenv("PATH", str(home / "bin") + os.pathsep + os.environ["PATH"])
        for variable, directory in (
            ("HOME", "home"), ("USERPROFILE", "home"), ("XDG_CONFIG_HOME", "config"),
            ("XDG_CACHE_HOME", "cache"), ("XDG_DATA_HOME", "data-home"), ("XDG_STATE_HOME", "state"),
        ):
            (home / directory).mkdir(exist_ok=True)
            patch.setenv(variable, str(home / directory))
        result = subprocess.run(
            ["xlings", "self", "init"], capture_output=True, text=True, timeout=30,
        )
        assert result.returncode == 0, result.stdout + result.stderr
        assert_xim_add_succeeds(PKG_FILE)
        yield home


@pytest.mark.index
def test_index_registration_and_search(isolated_home):
    result = subprocess.run(
        ["xlings", "search", under_test(PKG), "--agent"],
        capture_output=True, text=True, timeout=45,
    )
    assert result.returncode == 0, result.stdout + result.stderr
    assert PKG in result.stdout


@pytest.fixture(scope="module")
def installed_cli(isolated_home):
    target = under_test(PKG, VERSION)
    ok, output = XlingsClient.install(target, timeout=180)
    assert ok, output
    suffix = ".exe" if os.name == "nt" else ""
    shim = isolated_home / "subos" / "default" / "bin" / (PKG + suffix)
    namespace = target.split(":", 1)[0]
    payload = isolated_home / "data" / "xpkgs" / (namespace + "-x-arkade") / VERSION
    try:
        assert (payload / (PKG + suffix)).is_file(), output
        assert shim.is_file(), output
        assert XvmClient.info(PKG)["version"].split(":")[-1] == VERSION
        yield shim
    finally:
        ok, output = XlingsClient.remove(target)
        assert ok, output
        assert not payload.exists(), "Uninstall left arkade's payload"
        assert not shim.exists() and not shim.is_symlink(), "Uninstall left arkade's shim"
        assert not XvmClient.is_registered(PKG), "Uninstall left arkade's xvm registration"


@pytest.mark.lifecycle
def test_version_and_help(installed_cli):
    result = subprocess.run(
        [str(installed_cli), "version", "--json"], capture_output=True, text=True, timeout=15,
    )
    assert result.returncode == 0, result.stdout + result.stderr
    assert json.loads(result.stdout)["version"].lstrip("v") == VERSION
    help_result = subprocess.run(
        [str(installed_cli), "--help"], capture_output=True, text=True, timeout=15,
    )
    assert help_result.returncode == 0, help_result.stdout + help_result.stderr
    assert "search" in help_result.stdout


@pytest.mark.verify
def test_offline_catalog_search_ranks_exact_tool_first(installed_cli, tmp_path):
    # search uses the embedded catalog, not GitHub or an account/cluster.
    result = subprocess.run(
        [str(installed_cli), "search", "kubectl", "--format", "list"],
        cwd=tmp_path, capture_output=True, text=True, timeout=15,
    )
    assert result.returncode == 0, result.stdout + result.stderr
    assert result.stdout.splitlines()[0].startswith("1. kubectl (")
    assert "kubernetes" in result.stdout.lower()
    assert not any(tmp_path.iterdir()), "Read-only catalog search created files"
    assert not (Path(os.environ["HOME"]) / ".arkade").exists(), "Search installed managed apps"
