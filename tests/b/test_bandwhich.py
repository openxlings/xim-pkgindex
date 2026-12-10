"""Bandwhich's real CLI, payload and xvm lifecycle, without capturing traffic."""
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys

import pytest

from tests.lib.assertions import (
    assert_no_bashrc_modification, assert_no_direct_path_modification,
    assert_no_direct_pkg_manager, assert_no_exec_xvm, assert_no_typos,
    assert_required_fields, assert_uses_new_api, assert_valid_spec,
    assert_valid_type, assert_valid_xvm_node_kinds,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "bandwhich"
PKG_FILE = "pkgs/b/bandwhich.lua"
ROOT = Path(__file__).resolve().parents[2]
VERSION = "0.23.1"
SUPPORTED = pytest.mark.skipif(
    sys.platform not in ("linux", "darwin"), reason="Only Linux/macOS binaries are packaged"
)
ASSETS = (
    "bandwhich.1", "bandwhich.bash", "bandwhich.fish", "bandwhich.elv",
    "_bandwhich", "_bandwhich.ps1",
)


def run_xlings(*args):
    assert os.environ.get("XLINGS_HOME"), "Set an isolated XLINGS_HOME before running integration tests"
    executable = Path(xlings_home()) / "bin" / "xlings"
    if not executable.is_file():
        executable = shutil.which("xlings")
    assert executable, "Native xlings executable is required"
    result = subprocess.run(
        [str(executable), *args], capture_output=True, text=True, timeout=180,
    )
    assert result.returncode == 0, result.stdout + result.stderr
    assert "[error]" not in result.stdout + result.stderr, result.stdout + result.stderr
    return result.stdout


def run_bandwhich(shim, *args):
    return subprocess.run(
        [str(shim), *args], capture_output=True, text=True, timeout=15,
    )


class TestStatic:
    @pytest.mark.static
    def test_metadata(self):
        meta = parse_xpkg(PKG_FILE)
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_valid_xvm_node_kinds(meta)
        assert_no_typos(PKG_FILE)


class TestIsolation:
    @pytest.mark.isolation
    def test_subos_only(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)


@SUPPORTED
class TestIndex:
    @pytest.mark.index
    def test_register_and_search(self):
        run_xlings("config", "--add-xpkg", str(ROOT / PKG_FILE))
        assert PKG in run_xlings("search", under_test(PKG), "--agent")


@pytest.fixture(scope="module")
def installed_bandwhich():
    version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
    target = under_test(PKG, version)
    home = Path(xlings_home())
    base = home / "subos"
    subos = os.environ.get("XLINGS_TEST_SUBOS") or (
        "current" if (base / "current" / "bin").is_dir() else "default"
    )
    shim = base / subos / "bin" / PKG
    namespace = under_test(PKG).split(":", 1)[0]
    directory = home / "data" / "xpkgs" / f"{namespace}-x-{PKG}" / version
    run_xlings("install", target, "--yes", "--agent")
    try:
        assert shim.is_file(), f"Missing executable route: {shim}"
        assert (directory / PKG).is_file(), f"Missing real payload: {directory}"
        for asset in ASSETS:
            assert (directory / "assets" / asset).is_file(), f"Missing bundled {asset}"
        registry = json.loads((shim.parent.parent / ".xlings.json").read_text(encoding="utf-8"))
        assert (registry.get("workspace") or {}).get(PKG), "Missing xvm registration"
        yield shim, directory
    finally:
        run_xlings("remove", target, "--yes", "--agent")
        assert not shim.exists() and not shim.is_symlink(), "Uninstall left an xvm shim"
        assert not directory.exists(), "Uninstall left the payload"
        registry = json.loads((shim.parent.parent / ".xlings.json").read_text(encoding="utf-8"))
        assert not (registry.get("workspace") or {}).get(PKG), "Uninstall left xvm registration"


@SUPPORTED
class TestLifecycle:
    @pytest.mark.lifecycle
    def test_reinstall_preserves_real_payload(self, installed_bandwhich):
        shim, directory = installed_bandwhich
        before = (directory / PKG).stat()
        version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        run_xlings("install", under_test(PKG, version), "--yes", "--agent")
        after = (directory / PKG).stat()
        assert (after.st_size, after.st_mtime_ns) == (before.st_size, before.st_mtime_ns)
        result = run_bandwhich(shim, "--version")
        assert result.returncode == 0, result.stderr
        assert version in result.stdout.split()


@SUPPORTED
class TestVerify:
    @pytest.mark.verify
    def test_help_exposes_monitoring_controls(self, installed_bandwhich):
        shim, _ = installed_bandwhich
        result = run_bandwhich(shim, "--help")
        assert result.returncode == 0, result.stderr
        for option in ("--interface", "--raw", "--no-resolve", "--processes", "--connections"):
            assert option in result.stdout

    @pytest.mark.verify
    def test_missing_interface_diagnostic_without_capture(self, installed_bandwhich, tmp_path):
        shim, _ = installed_bandwhich
        # Longer than supported Unix interface names. Upstream resolves this
        # name before creating packet receivers, terminal or resolver threads.
        interface = "xlings-test-interface-that-cannot-exist"
        log = tmp_path / "bandwhich.log"
        result = run_bandwhich(
            shim, "--interface", interface, "--raw", "--no-resolve", "--log-to", str(log),
        )
        assert result.returncode != 0, "A nonexistent interface must not start monitoring"
        assert f"Cannot find interface {interface}" in result.stderr
        assert log.is_file(), "The real --log-to option must create its requested file"

    @pytest.mark.verify
    def test_invalid_units_rejected_before_capture(self, installed_bandwhich):
        shim, _ = installed_bandwhich
        result = run_bandwhich(shim, "--unit-family", "xlings-invalid-unit")
        assert result.returncode != 0
        assert "xlings-invalid-unit" in result.stderr
        assert "invalid value" in result.stderr
