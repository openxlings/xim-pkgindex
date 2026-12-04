"""xsv: isolated command routing and deterministic CSV transformations."""
import csv
import io
import os
from pathlib import Path
import platform
import subprocess

import pytest

from tests.lib.assertions import (
    assert_config_registers_package_name, assert_no_bashrc_modification,
    assert_no_direct_path_modification, assert_no_direct_pkg_manager,
    assert_no_exec_xvm, assert_no_typos, assert_required_fields,
    assert_uses_new_api, assert_valid_spec, assert_valid_type,
    assert_valid_xvm_node_kinds,
)
from tests.lib.platform_utils import current_platform, under_test
from tests.lib.xlings_client import XlingsClient
from tests.lib.xpkg_parser import parse_xpkg

PKG_FILE = "pkgs/x/xsv.lua"
VERSION = "0.13.0"
NATIVE = pytest.mark.skipif(
    current_platform() not in {"linux", "macosx", "windows"}
    or platform.machine().lower() not in {"x86_64", "amd64"},
    reason="upstream xsv 0.13.0 provides only x86_64 binaries for these platforms",
)


def isolated_home():
    home = os.environ.get("XLINGS_HOME")
    assert home, "xsv runtime tests require an isolated XLINGS_HOME"
    return Path(home)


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
        isolated_home()
        ok, output = XlingsClient.xim_add_xpkg(str(Path(PKG_FILE).resolve()))
        assert ok, output


@NATIVE
class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        isolated_home()
        version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        ok, output = XlingsClient.install(under_test("xsv", version))
        assert ok, output


@pytest.fixture
def program():
    home = isolated_home()
    subos_root = home / "subos"
    subos = os.environ.get("XLINGS_TEST_SUBOS") or (
        "current" if (subos_root / "current" / "bin").is_dir() else "default"
    )
    name = "xsv.exe" if os.name == "nt" else "xsv"
    shim = subos_root / subos / "bin" / name
    assert shim.is_file(), f"missing routed command: {shim}"
    namespace = under_test("xsv").split(":", 1)[0]
    version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
    payload = home / "data" / "xpkgs" / f"{namespace}-x-xsv" / version / name
    assert payload.is_file(), f"missing installed binary: {payload}"
    return shim


@NATIVE
class TestVerify:
    @pytest.mark.verify
    def test_version(self, program, tmp_path):
        result = subprocess.run([str(program), "--version"], cwd=tmp_path,
                                capture_output=True, text=True, timeout=20, check=True)
        assert os.environ.get("XLINGS_TEST_VERSION", VERSION) in result.stdout

    @pytest.mark.verify
    def test_select_search_count_and_stats(self, program, tmp_path):
        source = tmp_path / "input.csv"
        source.write_text('name,team,score\n"Alice, A.",blue,10\nBob,red,20\nCara,blue,30\n',
                          encoding="utf-8")

        def run(*args):
            result = subprocess.run([str(program), *args, str(source)], cwd=tmp_path,
                                    capture_output=True, text=True, timeout=20, check=True)
            return result.stdout

        assert list(csv.DictReader(io.StringIO(run("select", "name,score")))) == [
            {"name": "Alice, A.", "score": "10"},
            {"name": "Bob", "score": "20"},
            {"name": "Cara", "score": "30"},
        ]
        matches = csv.DictReader(io.StringIO(run("search", "--select", "team", "^blue$")))
        assert [row["name"] for row in matches] == ["Alice, A.", "Cara"]
        assert run("count").strip() == "3"
        stats = list(csv.DictReader(io.StringIO(run("stats", "--select", "score"))))
        assert len(stats) == 1
        assert stats[0]["field"] == "score"
        assert float(stats[0]["sum"]) == 60
        assert float(stats[0]["mean"]) == 20
