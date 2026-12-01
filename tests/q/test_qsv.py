"""qsv and qsvlite: isolated routing and deterministic CSV operations."""
import csv
import io
import os
from pathlib import Path
import subprocess

import pytest

from tests.lib.assertions import (
    assert_config_registers_package_name, assert_no_bashrc_modification,
    assert_no_direct_path_modification, assert_no_direct_pkg_manager,
    assert_no_exec_xvm, assert_no_typos, assert_required_fields,
    assert_uses_new_api, assert_valid_spec, assert_valid_type,
    assert_valid_xvm_node_kinds,
)
from tests.lib.platform_utils import under_test
from tests.lib.xpkg_parser import parse_xpkg

PKG_FILE = "pkgs/q/qsv.lua"
VERSION = "29.0.0"


def _home():
    home = os.environ.get("XLINGS_HOME")
    assert home, "qsv tests require an isolated XLINGS_HOME"
    return Path(home)


def _xlings(*args):
    executable = _home() / "bin" / ("xlings.exe" if os.name == "nt" else "xlings")
    assert executable.is_file(), f"missing isolated xlings: {executable}"
    return subprocess.run([str(executable), *args], capture_output=True,
                          text=True, timeout=180, check=True)


class TestStatic:
    @pytest.mark.static
    def test_metadata(self):
        meta = parse_xpkg(PKG_FILE)
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_valid_xvm_node_kinds(meta)
        assert_config_registers_package_name(meta)
        assert_no_typos(PKG_FILE)


class TestIsolation:
    @pytest.mark.isolation
    def test_subos_only(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)


class TestIndex:
    @pytest.mark.index
    def test_registration(self):
        _xlings("config", "--add-xpkg", str(Path(PKG_FILE).resolve()))


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        _xlings("install", under_test("qsv", version), "-y")


@pytest.fixture(params=("qsv", "qsvlite"))
def program(request):
    home = _home()
    base = home / "subos"
    subos = os.environ.get("XLINGS_TEST_SUBOS") or (
        "current" if (base / "current" / "bin").is_dir() else "default"
    )
    name = request.param + (".exe" if os.name == "nt" else "")
    shim = base / subos / "bin" / name
    assert shim.is_file(), f"missing routed executable: {shim}"
    version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
    namespace = "local" if under_test("qsv").startswith("local:") else "xim"
    payload = home / "data" / "xpkgs" / f"{namespace}-x-qsv" / version
    for file in (name, "LICENSE-MIT", "COPYING", "THIRD_PARTY_NOTICES.md", "README"):
        assert (payload / file).is_file(), f"missing payload: {payload / file}"
    if os.name == "nt":
        for dll in ("vcruntime140.dll", "vcruntime140_1.dll", "msvcp140.dll", "msvcp140_1.dll"):
            assert (payload / dll).is_file(), f"missing app-local runtime: {dll}"
    return shim


class TestVerify:
    @pytest.mark.verify
    def test_version(self, program, tmp_path):
        result = subprocess.run([str(program), "--version"], cwd=tmp_path,
                                capture_output=True, text=True, timeout=20, check=True)
        version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        assert version in result.stdout

    @pytest.mark.verify
    def test_select_filter_stats(self, program, tmp_path):
        source = tmp_path / "input.csv"
        source.write_text("name,team,score\nAlice,blue,10\nBob,red,20\nCara,blue,30\n",
                          encoding="utf-8")

        def run(*args):
            result = subprocess.run([str(program), *args, str(source)], cwd=tmp_path,
                                    capture_output=True, text=True, timeout=20, check=True)
            return list(csv.DictReader(io.StringIO(result.stdout)))

        assert run("select", "name,score") == [
            {"name": "Alice", "score": "10"},
            {"name": "Bob", "score": "20"},
            {"name": "Cara", "score": "30"},
        ]
        assert [row["name"] for row in run("search", "^blue$", "--select", "team")] == [
            "Alice", "Cara",
        ]
        stats = run("stats", "--select", "score")
        assert len(stats) == 1
        assert stats[0]["field"] == "score"
        assert float(stats[0]["sum"]) == 60
        assert float(stats[0]["min"]) == 10
        assert float(stats[0]["max"]) == 30
        assert float(stats[0]["mean"]) == 20
