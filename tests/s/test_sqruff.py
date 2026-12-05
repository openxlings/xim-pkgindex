"""sqruff metadata, isolation and offline SQL formatting/linting acceptance."""
import json
import os
from pathlib import Path
import subprocess

import pytest

from tests.lib.assertions import (
    assert_config_registers_package_name,
    assert_install_succeeds,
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

PKG = "sqruff"
PKG_FILE = "pkgs/s/sqruff.lua"
VERSION = "0.44.0"


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_metadata(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_no_typos(PKG_FILE)
        assert_valid_xvm_node_kinds(meta)
        assert_config_registers_package_name(meta)
        assert meta.spec == "2"
        assert meta.programs == [PKG]
        assert set(meta.platforms) == {"linux", "macosx", "windows"}


class TestIsolation:
    @pytest.mark.isolation
    @pytest.mark.parametrize("check", [
        assert_no_exec_xvm,
        assert_no_bashrc_modification,
        assert_no_direct_path_modification,
        assert_uses_new_api,
        assert_no_direct_pkg_manager,
    ])
    def test_isolation(self, check):
        check(PKG_FILE)


class TestIndex:
    @pytest.mark.index
    def test_register(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test(PKG, VERSION))


def run_sqruff(tmp_path, *args, sql=None):
    subos = os.environ.get("XLINGS_TEST_SUBOS", "current")
    bindir = Path(xlings_home()) / "subos" / subos / "bin"
    if not bindir.is_dir() and subos == "current":
        bindir = bindir.parent.parent / "default" / "bin"
    shim = bindir / ("sqruff.exe" if os.name == "nt" else "sqruff")
    assert shim.is_file(), f"Missing installed shim: {shim}"
    return subprocess.run(
        [str(shim), "--ignore-local-config", "--dialect", "ansi", *args],
        input=sql, capture_output=True, text=True, encoding="utf-8",
        cwd=tmp_path, timeout=15,
    )


class TestVerify:
    @pytest.mark.verify
    def test_version(self, tmp_path):
        result = run_sqruff(tmp_path, "--version")
        assert result.returncode == 0, result.stdout + result.stderr
        assert result.stdout.strip() == f"sqruff {VERSION}"

    @pytest.mark.verify
    def test_lint_and_fix_stdin(self, tmp_path):
        sql = "select  1 as answer;\n"
        result = run_sqruff(tmp_path, "lint", "--format", "json", "-", sql=sql)
        assert result.returncode == 1, result.stdout + result.stderr
        diagnostics = json.loads(result.stdout)
        assert any(item["code"] == "LT01" for item in diagnostics["<string>"])

        fixed = run_sqruff(tmp_path, "fix", "-", sql=sql)
        assert fixed.returncode == 0, fixed.stdout + fixed.stderr
        assert fixed.stdout == "select 1 as answer;\n"

        clean = run_sqruff(tmp_path, "lint", "--format", "json", "-", sql=fixed.stdout)
        assert clean.returncode == 0, clean.stdout + clean.stderr
        assert all(not items for items in json.loads(clean.stdout).values())

    @pytest.mark.verify
    def test_fix_file_is_idempotent(self, tmp_path):
        source = tmp_path / "query with spaces.sql"
        source.write_text("select  1 as answer;\n", encoding="utf-8")
        fixed = run_sqruff(tmp_path, "fix", str(source))
        assert fixed.returncode == 0, fixed.stdout + fixed.stderr
        assert source.read_text(encoding="utf-8") == "select 1 as answer;\n"
        again = run_sqruff(tmp_path, "fix", str(source))
        assert again.returncode == 0, again.stdout + again.stderr
        assert source.read_text(encoding="utf-8") == "select 1 as answer;\n"
