"""Official pdfcpu payload and offline PDF creation/merge verification."""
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
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG_FILE = "pkgs/p/pdfcpu.lua"
VERSION = "0.16.4"
ROOT = Path(__file__).resolve().parents[2]


def _xlings(*args):
    name = "xlings.exe" if os.name == "nt" else "xlings"
    candidate = Path(xlings_home()) / "bin" / name
    executable = str(candidate) if candidate.is_file() else shutil.which(name)
    assert executable, "native xlings executable missing"
    env = os.environ.copy()
    env["XLINGS_HOME"] = xlings_home()
    subos = os.environ.get("XLINGS_TEST_SUBOS", "default")
    env["XLINGS_BIN"] = str(Path(xlings_home()) / "subos" / subos / "bin")
    env["XLINGS_SUBOS_LIB"] = str(Path(xlings_home()) / "subos" / subos / "lib")
    result = subprocess.run([executable, *args], capture_output=True, text=True,
                            timeout=180, env=env)
    assert result.returncode == 0, result.stdout + result.stderr
    return result


@pytest.mark.static
def test_metadata():
    meta = parse_xpkg(PKG_FILE)
    for check in (assert_required_fields, assert_valid_spec, assert_valid_type,
                  assert_valid_xvm_node_kinds, assert_config_registers_package_name):
        check(meta)
    assert_no_typos(PKG_FILE)
    assert meta.name == "pdfcpu" and meta.spec == "2"
    assert meta.programs == ["pdfcpu"]
    assert meta.has_installed and meta.has_install and meta.has_uninstall


@pytest.mark.isolation
@pytest.mark.parametrize("check", [
    assert_no_exec_xvm, assert_no_bashrc_modification,
    assert_no_direct_path_modification, assert_no_direct_pkg_manager,
    assert_uses_new_api,
])
def test_subos_isolation(check):
    check(PKG_FILE)


@pytest.mark.index
def test_registration():
    _xlings("config", "--add-xpkg", str(ROOT / PKG_FILE))


@pytest.mark.lifecycle
def test_install():
    _xlings("install", under_test("pdfcpu", os.environ.get("XLINGS_TEST_VERSION", VERSION)), "-y")


@pytest.fixture
def pdfcpu_paths():
    home = Path(xlings_home())
    name = "pdfcpu.exe" if os.name == "nt" else "pdfcpu"
    base = home / "subos"
    subos = os.environ.get("XLINGS_TEST_SUBOS") or (
        "current" if (base / "current" / "bin").is_dir() else "default"
    )
    shim = base / subos / "bin" / name
    namespace = "local" if under_test("pdfcpu").startswith("local:") else "xim"
    payload = home / "data" / "xpkgs" / f"{namespace}-x-pdfcpu" / os.environ.get("XLINGS_TEST_VERSION", VERSION)
    for path in (shim, payload / name, payload / "LICENSE.txt", payload / "README.md"):
        assert path.is_file(), f"missing pdfcpu payload or shim: {path}"
    return shim, payload / name


@pytest.fixture
def pdfcpu_env(tmp_path):
    env = os.environ.copy()
    env.update(HOME=str(tmp_path), USERPROFILE=str(tmp_path),
               XDG_CONFIG_HOME=str(tmp_path / "config"),
               XDG_CACHE_HOME=str(tmp_path / "cache"),
               APPDATA=str(tmp_path / "appdata"),
               LOCALAPPDATA=str(tmp_path / "localappdata"))
    return env


def _pdfcpu(executable, env, *args):
    result = subprocess.run([str(executable), *map(str, args)], env=env,
                            capture_output=True, text=True, timeout=20)
    assert result.returncode == 0, result.stdout + result.stderr
    return result.stdout


@pytest.mark.verify
def test_version(pdfcpu_paths, pdfcpu_env):
    for executable in pdfcpu_paths:
        assert os.environ.get("XLINGS_TEST_VERSION", VERSION) in _pdfcpu(executable, pdfcpu_env, "version")


@pytest.mark.verify
def test_create_validate_merge(pdfcpu_paths, pdfcpu_env, tmp_path):
    executable = pdfcpu_paths[0]
    source = tmp_path / "page.json"
    source.write_text(json.dumps({"pages": {"1": {"content": {"text": [{
        "value": "Isolated pdfcpu document", "anchor": "center",
        "font": {"name": "Helvetica", "size": 12},
    }]}}}}), encoding="utf-8")
    single = tmp_path / "single.pdf"
    merged = tmp_path / "merged.pdf"
    _pdfcpu(executable, pdfcpu_env, "create", source, single)
    assert single.read_bytes().startswith(b"%PDF-")
    _pdfcpu(executable, pdfcpu_env, "validate", single)
    _pdfcpu(executable, pdfcpu_env, "merge", merged, single, single)
    _pdfcpu(executable, pdfcpu_env, "validate", merged)
    for document, count in ((single, 1), (merged, 2)):
        info = json.loads(_pdfcpu(executable, pdfcpu_env, "info", "--json", document))
        assert info["infos"][0]["pageCount"] == count
