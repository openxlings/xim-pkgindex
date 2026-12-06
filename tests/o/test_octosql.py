"""OctoSQL portable binaries, isolated lifecycle, and offline CSV SQL queries."""
import csv
import io
import json
import os
from pathlib import Path
import re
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
    assert_uninstall_succeeds,
    assert_uses_new_api,
    assert_valid_spec,
    assert_valid_type,
    assert_valid_xvm_node_kinds,
    assert_xim_add_succeeds,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "octosql"
PKG_FILE = "pkgs/o/octosql.lua"


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    @pytest.mark.parametrize("check", [
        assert_required_fields,
        assert_valid_spec,
        assert_valid_type,
        assert_config_registers_package_name,
        assert_valid_xvm_node_kinds,
    ])
    def test_metadata(self, meta, check):
        check(meta)

    @pytest.mark.static
    def test_no_typos(self):
        assert_no_typos(PKG_FILE)


class TestIsolation:
    @pytest.mark.isolation
    @pytest.mark.parametrize("check", [
        assert_no_bashrc_modification,
        assert_no_direct_path_modification,
        assert_no_direct_pkg_manager,
        assert_no_exec_xvm,
        assert_uses_new_api,
    ])
    def test_subos_compliance(self, check):
        check(PKG_FILE)

    @pytest.mark.isolation
    def test_portable_hooks(self, meta):
        assert set(meta.imports) <= {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.xvm",
            "xim.pkgindex.payload", "xim.pkgindex.shell", "xim.pkgindex.winpath",
        }
        assert not re.search(
            r"\b(?:path\.|is_host\(|try\s*\{|raise\(|os\.(?:host|arch|curdir|exists|execv|files)\()",
            meta.raw_content,
        )


class TestIndex:
    @pytest.mark.index
    def test_register(self):
        assert_xim_add_succeeds(PKG_FILE)


@pytest.fixture(scope="module")
def installed_octosql():
    home = Path(xlings_home())
    subos = home / "subos" / os.environ.get("XLINGS_TEST_SUBOS", "current")
    if subos.name == "current" and not subos.is_dir():
        subos = home / "subos" / "default"
    exe = "octosql.exe" if os.name == "nt" else "octosql"
    shim = subos / "bin" / exe
    registry = subos / ".xlings.json"
    payloads = home / "data" / "xpkgs"
    assert_install_succeeds(under_test(PKG), timeout=300)
    try:
        assert shim.is_file(), f"Missing OctoSQL shim: {shim}"
        assert PKG in (json.loads(registry.read_text(encoding="utf-8")).get("workspace") or {})
        binaries = list(payloads.glob(f"*-x-{PKG}/*/{exe}"))
        assert binaries, "Installation must contain the real OctoSQL executable"
        for binary in binaries:
            assert (binary.parent / "LICENSE").is_file()
            assert (binary.parent / "README.md").is_file()
        yield shim
    finally:
        assert_uninstall_succeeds(under_test(PKG))
        assert not os.path.lexists(shim), f"OctoSQL shim leaked after uninstall: {shim}"
        assert PKG not in (json.loads(registry.read_text(encoding="utf-8")).get("workspace") or {})
        assert not list(payloads.glob(f"*-x-{PKG}/*/{exe}")), "OctoSQL payload leaked after uninstall"


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self, installed_octosql):
        assert os.access(installed_octosql, os.X_OK)


@pytest.fixture
def octosql(installed_octosql, tmp_path):
    env = {k: v for k, v in os.environ.items() if not k.startswith("OCTOSQL_")}
    env.update(
        HOME=str(tmp_path), USERPROFILE=str(tmp_path),
        XDG_CONFIG_HOME=str(tmp_path), OCTOSQL_NO_TELEMETRY="1",
    )

    def run(*args):
        return subprocess.run(
            [str(installed_octosql), *args], cwd=tmp_path, env=env,
            capture_output=True, text=True, encoding="utf-8", timeout=30,
        )

    return run


class TestVerify:
    @pytest.mark.verify
    def test_version(self, octosql):
        result = octosql("--version")
        assert result.returncode == 0, result.stderr
        version = os.environ.get("XLINGS_TEST_VERSION", "0.13.0")
        assert f"octosql version {version}" in result.stdout, result.stdout

    @pytest.mark.verify
    def test_offline_csv_aggregation(self, octosql, tmp_path):
        (tmp_path / "sales.csv").write_text(
            "team,amount\nred,2\nblue,5\nred,3\nblue,1\n", encoding="utf-8",
        )
        result = octosql(
            "--output", "csv",
            "SELECT team, SUM(amount) AS total FROM sales.csv "
            "WHERE amount >= 2 GROUP BY team ORDER BY team",
        )
        assert result.returncode == 0, result.stderr
        assert list(csv.DictReader(io.StringIO(result.stdout))) == [
            {"team": "blue", "total": "5"},
            {"team": "red", "total": "5"},
        ]
        assert not (tmp_path / ".octosql" / "telemetry").exists()

    @pytest.mark.verify
    def test_unknown_column_rejected(self, octosql, tmp_path):
        (tmp_path / "sales.csv").write_text("team,amount\nred,2\n", encoding="utf-8")
        result = octosql("--output", "csv", "SELECT missing FROM sales.csv")
        assert result.returncode != 0
        assert "unknown variable: 'missing'" in result.stderr, result.stderr
