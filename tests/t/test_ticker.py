"""Ticker metadata, isolation, installed payload and deterministic offline CLI checks."""
import os
from pathlib import Path
import re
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
    assert_xvm_registered,
)
from tests.lib.platform_utils import under_test, xlings_home, xpkgs_dir
from tests.lib.xpkg_parser import parse_xpkg

PKG = "ticker"
PKG_FILE = "pkgs/t/ticker.lua"
VERSION = "5.3.0"
REPO = Path(__file__).resolve().parents[2]


def _xlings(*args):
    suffix = ".exe" if os.name == "nt" else ""
    binary = Path(xlings_home()) / "bin" / ("xlings" + suffix)
    command = str(binary) if binary.is_file() else shutil.which("xlings")
    assert command, "xlings is required for index and lifecycle checks"
    result = subprocess.run(
        [command, *args], capture_output=True, text=True, encoding="utf-8",
        errors="replace", timeout=180,
    )
    output = result.stdout + result.stderr
    assert result.returncode == 0 and "[error]" not in output.lower(), output
    return output


def _ticker(*args):
    base = Path(xlings_home()) / "subos"
    exe = "ticker.exe" if os.name == "nt" else "ticker"
    subos = os.environ.get("XLINGS_TEST_SUBOS", "current")
    shim = base / subos / "bin" / exe
    if not shim.is_file():
        shim = base / "default" / "bin" / exe
    assert shim.is_file(), f"Missing ticker shim: {shim}"
    return subprocess.run(
        [str(shim), *args], capture_output=True, text=True, encoding="utf-8",
        errors="replace", timeout=15,
    )


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    @pytest.mark.parametrize("check", [
        assert_required_fields, assert_valid_spec, assert_valid_type,
        assert_config_registers_package_name, assert_valid_xvm_node_kinds,
    ])
    def test_metadata(self, meta, check):
        check(meta)

    @pytest.mark.static
    def test_no_typos(self):
        assert_no_typos(PKG_FILE)


class TestIsolation:
    @pytest.mark.isolation
    @pytest.mark.parametrize("check", [
        assert_no_exec_xvm, assert_no_bashrc_modification,
        assert_no_direct_path_modification, assert_no_direct_pkg_manager,
        assert_uses_new_api,
    ])
    def test_isolation(self, check):
        check(PKG_FILE)

    @pytest.mark.isolation
    def test_portable_runtime(self, meta):
        imports = set(re.findall(r'import\("([^"]+)"\)', meta.raw_content))
        assert imports <= {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.xvm",
            "xim.pkgindex.payload", "xim.pkgindex.shell",
        }
        assert not re.search(
            r'\b(?:path\.|is_host\(|os\.(?:host|arch|curdir|execv)\(|raise\()',
            meta.raw_content,
        )


class TestIndex:
    @pytest.mark.index
    def test_register(self):
        _xlings("config", "--add-xpkg", str(REPO / PKG_FILE), "--agent")


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        _xlings("install", under_test(PKG), "--yes", "--agent")
        version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        exe = "ticker.exe" if os.name == "nt" else "ticker"
        roots = list(Path(xpkgs_dir()).glob(f"*-x-ticker/{version}"))
        assert any(all((root / name).is_file() for name in (exe, "LICENSE", "README.md"))
                   for root in roots), f"Missing ticker executable/license/readme: {roots}"


class TestVerify:
    @pytest.mark.verify
    def test_version(self):
        result = _ticker("--version")
        assert result.returncode == 0, result.stderr
        assert os.environ.get("XLINGS_TEST_VERSION", VERSION) in result.stdout

    @pytest.mark.verify
    def test_help(self):
        result = _ticker("--help")
        assert result.returncode == 0, result.stderr
        assert "--watchlist" in result.stdout and "--config" in result.stdout
        result = _ticker("print", "--help")
        assert result.returncode == 0, result.stderr
        assert "--format" in result.stdout and "summary" in result.stdout

    @pytest.mark.verify
    def test_malformed_config_rejected_without_modification(self, tmp_path):
        # Parsing fails before initContext retrieves symbols or starts quote feeds.
        config = tmp_path / "invalid portfolio.yaml"
        original = b"lots: [\n"
        config.write_bytes(original)
        result = _ticker("--config", str(config))
        output = result.stdout + result.stderr
        assert result.returncode != 0, output
        assert "invalid config:" in output and "yaml:" in output, output
        assert config.read_bytes() == original

    @pytest.mark.verify
    def test_missing_config_reports_path_without_creating_it(self, tmp_path):
        config = tmp_path / "missing portfolio.yaml"
        result = _ticker("--config", str(config))
        output = result.stdout + result.stderr
        assert result.returncode != 0, output
        assert "invalid config:" in output and config.name in output, output
        assert not config.exists()

    @pytest.mark.verify
    def test_xvm_registered(self):
        assert_xvm_registered(PKG)
