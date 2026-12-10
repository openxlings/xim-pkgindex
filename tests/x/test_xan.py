"""Official xan archives, isolated installation, and offline CSV transformations."""
import csv
import io
import os
from pathlib import Path
import re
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

PKG = "xan"
VERSION = "0.61.0"
PKG_FILE = "pkgs/x/xan.lua"
ROOT = Path(__file__).resolve().parents[2]


def _xlings(*args):
    result = subprocess.run(
        ["xlings", *args, "--agent"], capture_output=True, text=True, timeout=300,
    )
    assert result.returncode == 0, result.stdout + result.stderr
    assert not re.search(r"\[error\]|failed:", result.stdout + result.stderr, re.I)
    return result.stdout + result.stderr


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
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)
        assert meta.name == PKG
        assert meta.spec == "2"
        assert meta.programs == [PKG]
        assert set(meta.platforms) == {"linux", "macosx", "windows"}
        assert meta.has_installed


class TestIsolation:
    @pytest.mark.isolation
    @pytest.mark.parametrize("check", [
        assert_no_exec_xvm, assert_no_bashrc_modification,
        assert_no_direct_path_modification, assert_uses_new_api,
        assert_no_direct_pkg_manager,
    ])
    def test_isolation(self, check):
        check(PKG_FILE)

    @pytest.mark.isolation
    def test_portable_hooks(self, meta):
        assert set(meta.imports) <= {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.xvm",
            "xim.pkgindex.payload", "xim.pkgindex.shell",
        }
        assert not re.search(r"\b(?:path\.|is_host\(|os\.host\(|raise\()", meta.raw_content)


class TestIndex:
    @pytest.mark.index
    def test_registration(self):
        _xlings("config", "--add-xpkg", str(ROOT / PKG_FILE))
        assert PKG in _xlings("search", PKG)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        _xlings("install", under_test(PKG, VERSION), "--yes")


@pytest.fixture
def shim():
    suffix = ".exe" if os.name == "nt" else ""
    base = Path(xlings_home()) / "subos"
    requested = os.environ.get("XLINGS_TEST_SUBOS")
    candidates = [base / requested] if requested else [base / "current", base / "default"]
    for subos in candidates:
        path = subos / "bin" / (PKG + suffix)
        if path.is_file():
            return path
    pytest.fail(f"Missing xvm shim in {candidates}")


class TestVerify:
    @pytest.mark.verify
    def test_version(self, shim):
        result = subprocess.run([str(shim), "--version"], capture_output=True, text=True, timeout=15)
        assert result.returncode == 0, result.stdout + result.stderr
        assert result.stdout.strip() == VERSION

    @pytest.mark.verify
    def test_payload(self):
        namespace = under_test(PKG).split(":")[0]
        root = Path(xlings_home()) / "data" / "xpkgs" / f"{namespace}-x-{PKG}" / VERSION
        files = ["xan.exe", "vcruntime140.dll"] if os.name == "nt" else ["xan"]
        for name in files:
            assert (root / name).is_file(), f"Missing payload: {root / name}"
            assert (root / name).stat().st_size > 0

    @pytest.mark.verify
    def test_offline_csv(self, shim, tmp_path):
        source = tmp_path / "sample.csv"
        source.write_text("name,score,city\nAlice,3,Paris\nBob,8,Rome\nCara,10,Paris\n", encoding="utf-8")
        selected = subprocess.run(
            [str(shim), "select", "city,name", str(source)],
            capture_output=True, text=True, timeout=15,
        )
        assert selected.returncode == 0, selected.stdout + selected.stderr
        assert list(csv.reader(io.StringIO(selected.stdout))) == [
            ["city", "name"], ["Paris", "Alice"], ["Rome", "Bob"], ["Paris", "Cara"],
        ]
        filtered = subprocess.run(
            [str(shim), "filter", "score >= 8", str(source)],
            capture_output=True, text=True, timeout=15,
        )
        assert filtered.returncode == 0, filtered.stdout + filtered.stderr
        assert list(csv.reader(io.StringIO(filtered.stdout))) == [
            ["name", "score", "city"], ["Bob", "8", "Rome"], ["Cara", "10", "Paris"],
        ]
        invalid = subprocess.run(
            [str(shim), "filter", "score >=", str(source)],
            capture_output=True, text=True, timeout=15,
        )
        assert invalid.returncode != 0, "Malformed expression was accepted"
        assert "could not parse expression" in invalid.stderr
