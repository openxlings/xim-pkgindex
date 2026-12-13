"""yamlfmt metadata, isolation and offline formatting through the installed shim."""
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
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG_FILE = "pkgs/y/yamlfmt.lua"
VERSION = "0.21.0"


@pytest.mark.static
def test_metadata():
    meta = parse_xpkg(PKG_FILE)
    for check in (assert_required_fields, assert_valid_spec, assert_valid_type,
                  assert_valid_xvm_node_kinds, assert_config_registers_package_name):
        check(meta)
    assert_no_typos(PKG_FILE)
    assert set(meta.platforms) == {"linux", "macosx", "windows"}


@pytest.mark.isolation
@pytest.mark.parametrize("check", [
    assert_no_exec_xvm, assert_no_bashrc_modification,
    assert_no_direct_path_modification, assert_uses_new_api,
    assert_no_direct_pkg_manager,
])
def test_isolation(check):
    check(PKG_FILE)


@pytest.mark.index
def test_register():
    assert_xim_add_succeeds(PKG_FILE)


def _xlings():
    name = "xlings.exe" if os.name == "nt" else "xlings"
    candidate = Path(xlings_home()) / "bin" / name
    executable = str(candidate) if candidate.is_file() else shutil.which(name)
    assert executable, "xlings executable is missing"
    return executable


def _shim():
    name = "yamlfmt.exe" if os.name == "nt" else "yamlfmt"
    base = Path(xlings_home()) / "subos"
    for subos in dict.fromkeys((os.environ.get("XLINGS_TEST_SUBOS", "current"), "default")):
        candidate = base / subos / "bin" / name
        if candidate.is_file():
            return candidate
    pytest.fail(f"Missing yamlfmt shim under {base}")


@pytest.mark.lifecycle
def test_install():
    env = os.environ.copy()
    subos = Path(xlings_home()) / "subos" / os.environ.get("XLINGS_TEST_SUBOS", "default")
    env["XLINGS_BIN"] = str(subos / "bin")
    env["XLINGS_SUBOS_LIB"] = str(subos / "lib")
    result = subprocess.run([_xlings(), "install", under_test("yamlfmt"), "-y"],
                            capture_output=True, text=True, timeout=180, env=env)
    assert result.returncode == 0, result.stdout + result.stderr
    assert _shim().is_file()


@pytest.mark.verify
@pytest.mark.parametrize("flag,expected", [
    ("--version", os.environ.get("XLINGS_TEST_VERSION", VERSION)),
    ("--help", "-lint"),
])
def test_cli(flag, expected, tmp_path):
    result = subprocess.run([str(_shim()), flag], cwd=tmp_path, capture_output=True,
                            text=True, check=True, timeout=15, stdin=subprocess.DEVNULL)
    assert expected in result.stdout + result.stderr


@pytest.mark.verify
def test_format_and_lint(tmp_path):
    source = tmp_path / "sample.yaml"
    original = "name:    yamlfmt\nitems: [one,two]\n"
    source.write_text(original, encoding="utf-8")
    command = [str(_shim()), "-no_global_conf"]

    def run(*args):
        return subprocess.run([*command, *args, str(source)], cwd=tmp_path,
                              capture_output=True, text=True, timeout=15,
                              stdin=subprocess.DEVNULL)

    unformatted = run("-lint")
    assert unformatted.returncode == 1, unformatted.stdout + unformatted.stderr
    assert source.read_text(encoding="utf-8") == original
    formatted = run()
    assert formatted.returncode == 0, formatted.stdout + formatted.stderr
    assert source.read_text(encoding="utf-8") == "name: yamlfmt\nitems: [one, two]\n"
    clean = run("-lint")
    assert clean.returncode == 0, clean.stdout + clean.stderr
