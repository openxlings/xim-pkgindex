"""Native py-spy wheels: isolated installation and disposable-child sampling."""
import json
import os
from pathlib import Path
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
from tests.lib.xpkg_parser import parse_xpkg

RECIPE = Path(__file__).resolve().parents[2] / "pkgs/p/py-spy.lua"
EXE = "py-spy.exe" if os.name == "nt" else "py-spy"


@pytest.mark.static
def test_metadata():
    meta = parse_xpkg(str(RECIPE))
    for check in (assert_required_fields, assert_valid_spec, assert_valid_type,
                  assert_config_registers_package_name, assert_valid_xvm_node_kinds):
        check(meta)
    assert_no_typos(str(RECIPE))


@pytest.mark.isolation
def test_isolation():
    for check in (assert_no_exec_xvm, assert_no_bashrc_modification,
                  assert_no_direct_path_modification, assert_no_direct_pkg_manager,
                  assert_uses_new_api):
        check(str(RECIPE))


@pytest.mark.index
def test_index():
    assert_xim_add_succeeds(str(RECIPE))


def run_xlings(*args):
    result = subprocess.run(["xlings", *args], capture_output=True, text=True,
                            encoding="utf-8", timeout=180)
    output = result.stdout + result.stderr
    assert result.returncode == 0 and "[error]" not in output.lower(), output
    return output


@pytest.fixture(scope="module")
def installed_profiler():
    coordinate = under_test("py-spy", "0.4.4")
    run_xlings("install", coordinate, "-y")
    home = Path(xlings_home())
    namespace = coordinate.split(":", 1)[0]
    root = home / "data/xpkgs" / f"{namespace}-x-py-spy" / "0.4.4"
    assert (root / EXE).is_file(), f"Missing native profiler: {root}"
    assert (root / "LICENSE").is_file()
    if os.name == "nt":
        assert (root / "vcruntime140.dll").is_file()
    subos = os.environ.get("XLINGS_TEST_SUBOS", "current")
    shim = home / "subos" / subos / "bin" / EXE
    if not shim.is_file() and subos == "current":
        shim = home / "subos/default/bin" / EXE
    assert shim.is_file(), f"Missing xvm-routed executable: {shim}"
    try:
        yield str(shim)
    finally:
        run_xlings("remove", coordinate, "-y")
        assert not (root / EXE).exists(), "Profiler payload leaked after uninstall"
        assert not shim.exists(), "Profiler shim leaked after uninstall"
        for registry in (home / "subos").glob("*/.xlings.json"):
            workspace = json.loads(registry.read_text(encoding="utf-8")).get("workspace") or {}
            assert "py-spy" not in workspace, f"Profiler registration leaked: {registry}"


@pytest.mark.lifecycle
def test_install(installed_profiler):
    result = subprocess.run([installed_profiler, "--version"], capture_output=True,
                            text=True, timeout=15)
    assert result.returncode == 0, result.stderr
    assert "py-spy 0.4.4" in result.stdout


@pytest.mark.verify
def test_profile_disposable_child(installed_profiler, tmp_path):
    # py-spy launches only this bounded child: never attach to existing processes.
    workload = tmp_path / "py_spy_workload.py"
    workload.write_text(
        "import time\n"
        "def py_spy_workload():\n"
        "    deadline = time.monotonic() + 3\n"
        "    while time.monotonic() < deadline:\n"
        "        sum(range(1000))\n"
        "py_spy_workload()\n", encoding="utf-8")
    output = tmp_path / "profile.txt"
    result = subprocess.run(
        [installed_profiler, "record", "--format", "raw", "--duration", "1",
         "--rate", "50", "--output", str(output), "--", sys.executable, str(workload)],
        cwd=tmp_path, capture_output=True, text=True, timeout=20)
    diagnostic = result.stdout + result.stderr
    # macOS task_for_pid and restrictive containers can prohibit sampling even
    # one's own child. Never elevate privileges or change host security policy.
    if sys.platform == "darwin" and result.returncode != 0 and "requires root on OSX" in diagnostic:
        pytest.skip("Upstream requires root for macOS profiling; no privilege escalation: " + diagnostic)
    if result.returncode != 0 and any(message in diagnostic.lower() for message in (
        "permission denied", "operation not permitted")):
        pytest.skip("Host process-inspection policy denies disposable-child profiling: " + diagnostic)
    assert result.returncode == 0, diagnostic
    samples = output.read_text(encoding="utf-8")
    assert "py_spy_workload" in samples, samples
    assert any(line.rsplit(" ", 1)[-1].isdigit() and int(line.rsplit(" ", 1)[-1]) > 0
               for line in samples.splitlines()), samples
