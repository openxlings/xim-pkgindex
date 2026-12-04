"""Tests for the cs structurally aware code-search package."""
import os
from pathlib import Path
import re
import subprocess

import pytest

from tests.lib.assertions import (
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
    assert_xim_add_succeeds,
    assert_xvm_registered,
)
from tests.lib.platform_utils import skip_if_not, under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "cs"
PKG_FILE = "pkgs/c/cs.lua"
VERSION = "3.2.0"
REPO = Path(__file__).resolve().parents[2]


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_required_fields(self, meta):
        assert_required_fields(meta)

    @pytest.mark.static
    def test_valid_spec(self, meta):
        assert_valid_spec(meta)

    @pytest.mark.static
    def test_valid_type(self, meta):
        assert_valid_type(meta)

    @pytest.mark.static
    def test_no_typos(self):
        assert_no_typos(PKG_FILE)

    @pytest.mark.static
    def test_release_matrix(self, meta):
        assert meta.name == PKG
        assert meta.programs == ["cs"]
        source = Path(PKG_FILE).read_text(encoding="utf-8")
        assert 'latest"] = { ref = "3.2.0" }' in source
        assert len(re.findall(r'sha256\s*=\s*"[0-9a-f]{64}"', source)) == 6
        for platform in ("linux", "macosx", "windows"):
            assert platform in meta.platforms


class TestIndex:
    @pytest.mark.index
    def test_xim_add(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestIsolation:
    @pytest.mark.isolation
    def test_no_exec_xvm(self):
        assert_no_exec_xvm(PKG_FILE)

    @pytest.mark.isolation
    def test_no_bashrc(self):
        assert_no_bashrc_modification(PKG_FILE)

    @pytest.mark.isolation
    def test_no_path_modification(self):
        assert_no_direct_path_modification(PKG_FILE)

    @pytest.mark.isolation
    def test_no_package_manager(self):
        assert_no_direct_pkg_manager(PKG_FILE)

    @pytest.mark.isolation
    def test_new_api(self):
        assert_uses_new_api(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    @skip_if_not("linux")
    def test_install(self):
        assert_install_succeeds(under_test(PKG), timeout=180)


class TestVerify:
    def _cs(self):
        subos = os.environ.get("XLINGS_TEST_SUBOS", "default")
        suffix = ".exe" if os.name == "nt" else ""
        shim = Path(xlings_home()) / "subos" / subos / "bin" / ("cs" + suffix)
        assert shim.is_file(), f"Missing cs xvm shim: {shim}"
        return shim

    @pytest.mark.verify
    @skip_if_not("linux")
    def test_version(self):
        result = subprocess.run([str(self._cs()), "--version"], text=True,
                                capture_output=True, timeout=15)
        assert result.returncode == 0, result.stdout + result.stderr
        assert VERSION in result.stdout + result.stderr

    @pytest.mark.verify
    @skip_if_not("linux")
    def test_search_returns_matching_source_line(self, tmp_path):
        source = tmp_path / "sample.go"
        source.write_text(
            'package demo\nfunc LocateTheTarget() string { return "needle found" }\n',
            encoding="utf-8",
        )
        result = subprocess.run(
            [str(self._cs()), "needle", "--dir", str(tmp_path),
             "--snippet-mode=grep", "--color=never"],
            text=True,
            capture_output=True,
            timeout=30,
        )
        assert result.returncode == 0, result.stdout + result.stderr
        output = result.stdout + result.stderr
        assert "sample.go" in output
        assert "2 func LocateTheTarget() string { return \"needle found\" }" in output

    @pytest.mark.verify
    @skip_if_not("linux")
    def test_search_without_matches_is_empty_success(self, tmp_path):
        (tmp_path / "sample.txt").write_text("nothing relevant\n", encoding="utf-8")
        result = subprocess.run(
            [str(self._cs()), "absentneedle", "--dir", str(tmp_path),
             "--snippet-mode=grep", "--color=never"],
            text=True,
            capture_output=True,
            timeout=30,
        )
        assert result.returncode == 0, result.stdout + result.stderr
        assert not result.stdout.strip()
        assert not result.stderr.strip()

    @pytest.mark.verify
    @skip_if_not("linux")
    def test_xvm_registered(self):
        assert_xvm_registered(PKG)
