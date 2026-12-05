"""Official UPX lifecycle and a real executable compression round trip."""
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess

import pytest

from tests.lib.assertions import (
    assert_no_bashrc_modification, assert_no_direct_path_modification,
    assert_no_direct_pkg_manager, assert_no_exec_xvm, assert_no_typos,
    assert_required_fields, assert_uses_new_api, assert_valid_spec,
    assert_valid_type, assert_valid_xvm_node_kinds,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

ROOT = Path(__file__).resolve().parents[2]
PKG_FILE = "pkgs/u/upx.lua"
VERSION = "5.3.1"
EXE = "upx.exe" if os.name == "nt" else "upx"


def run_xlings(*args):
    assert os.environ.get("XLINGS_HOME"), "Set an isolated XLINGS_HOME"
    binary = Path(xlings_home()) / "bin" / ("xlings.exe" if os.name == "nt" else "xlings")
    command = str(binary) if binary.is_file() else shutil.which("xlings")
    assert command, "xlings is required"
    result = subprocess.run([command, *args], capture_output=True, text=True,
                            encoding="utf-8", errors="replace", timeout=120)
    output = result.stdout + result.stderr
    assert result.returncode == 0 and "[error]" not in output.lower(), output
    return output


def shim():
    base = Path(xlings_home()) / "subos"
    subos = os.environ.get("XLINGS_TEST_SUBOS")
    for name in ([subos] if subos else ["current", "default"]):
        path = base / name / "bin" / EXE
        if path.is_file():
            return path
    pytest.fail("No installed UPX shim")


def payload():
    version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
    paths = list((Path(xlings_home()) / "data" / "xpkgs").glob(f"*-x-upx/{version}/{EXE}"))
    assert len(paths) == 1, paths
    return paths[0]


def run_upx(*args):
    result = subprocess.run([str(shim()), *map(str, args)], capture_output=True,
                            text=True, timeout=20)
    assert result.returncode == 0, result.stdout + result.stderr
    return result.stdout + result.stderr


def digest(path):
    with path.open("rb") as source:
        return hashlib.file_digest(source, "sha256").digest()


class TestStatic:
    @pytest.mark.static
    def test_package_contract(self):
        meta = parse_xpkg(PKG_FILE)
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_valid_xvm_node_kinds(meta)
        assert_no_typos(PKG_FILE)


class TestIsolation:
    @pytest.mark.isolation
    def test_no_global_changes(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)


class TestIndex:
    @pytest.mark.index
    def test_register_and_search(self):
        run_xlings("config", "--add-xpkg", str(ROOT / PKG_FILE))
        assert "upx" in run_xlings("search", under_test("upx"), "--agent")


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install_reinstall_and_remove(self):
        target = under_test("upx", os.environ.get("XLINGS_TEST_VERSION", VERSION))
        run_xlings("install", target, "--yes", "--agent")
        route = shim()
        binary = payload()
        for name in ("LICENSE", "COPYING", "README"):
            assert (binary.parent / name).is_file()
        assert os.environ.get("XLINGS_TEST_VERSION", VERSION) in run_upx("--version")
        run_xlings("install", target, "--yes", "--agent")
        run_xlings("list", "upx", "--agent")
        run_xlings("remove", target, "--yes", "--agent")
        assert not route.exists() and not route.is_symlink()
        assert not binary.parent.exists()
        registry = json.loads((route.parent.parent / ".xlings.json").read_text(encoding="utf-8"))
        assert not (registry.get("workspace") or {}).get("upx")
        # Leave the package installed for verify tests and the harness cleanup.
        run_xlings("install", target, "--yes", "--agent")


class TestVerify:
    @pytest.mark.verify
    def test_pack_test_execute_and_restore(self, tmp_path):
        # Official binaries are UPX-packed; obtain an unmodified native fixture.
        sample = tmp_path / EXE
        run_upx("--no-progress", "-d", "-o", sample, payload())
        original_digest, original_size = digest(sample), sample.stat().st_size
        run_upx("--no-progress", "--fast", sample)
        assert sample.stat().st_size < original_size
        run_upx("-t", sample)
        result = subprocess.run([str(sample), "--version"], capture_output=True,
                                text=True, timeout=20, check=True)
        assert os.environ.get("XLINGS_TEST_VERSION", VERSION) in result.stdout
        run_upx("--no-progress", "-d", sample)
        assert digest(sample) == original_digest
