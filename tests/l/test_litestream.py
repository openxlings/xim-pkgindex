"""Litestream recipe checks and deterministic, offline client verification."""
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

PKG = "litestream"
PKG_FILE = "pkgs/l/litestream.lua"
VERSION = "0.5.18"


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
        assert meta.spec == "2"
        assert meta.name == PKG
        assert meta.programs == [PKG]
        assert set(meta.platforms) == {"linux", "macosx", "windows"}
        assert meta.has_installed and meta.has_install and meta.has_config and meta.has_uninstall


class TestIsolation:
    @pytest.mark.isolation
    @pytest.mark.parametrize("check", [
        assert_no_exec_xvm,
        assert_no_bashrc_modification,
        assert_no_direct_path_modification,
        assert_no_direct_pkg_manager,
        assert_uses_new_api,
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
        assert_install_succeeds(under_test(PKG, VERSION), timeout=180)


class TestVerify:
    def _run(self, tmp_path, *args):
        home = Path(xlings_home())
        bindir = home / "subos" / os.environ.get("XLINGS_TEST_SUBOS", "current") / "bin"
        if not bindir.is_dir():
            bindir = home / "subos" / "default" / "bin"
        shim = bindir / ("litestream.exe" if os.name == "nt" else "litestream")
        assert shim.is_file(), f"Missing installed shim: {shim}"
        env = {key: value for key, value in os.environ.items() if not key.startswith("LITESTREAM_")}
        env.update(HOME=str(tmp_path), USERPROFILE=str(tmp_path), XDG_CONFIG_HOME=str(tmp_path))
        result = subprocess.run(
            [str(shim), *args], cwd=tmp_path, env=env,
            stdin=subprocess.DEVNULL, capture_output=True, text=True,
            encoding="utf-8", timeout=15,
        )
        assert result.returncode == 0, result.stdout + result.stderr
        return result.stdout + result.stderr

    @pytest.mark.verify
    def test_version_and_help(self, tmp_path):
        assert self._run(tmp_path, "version").strip() == os.environ.get("XLINGS_TEST_VERSION", VERSION)
        help_text = self._run(tmp_path, "--help")
        assert "replicating SQLite databases" in help_text
        assert "restore" in help_text and "replicate" in help_text
        assert not list(tmp_path.iterdir()), "Informational commands must not write config or start services"

    @pytest.mark.verify
    def test_list_offline_database_config(self, tmp_path):
        database = tmp_path / "example.db"
        replica = tmp_path / "replica"
        config = tmp_path / "litestream.yml"
        # JSON strings also quote paths safely in YAML, including Windows paths.
        config.write_text(
            f"dbs:\n  - path: {json.dumps(str(database))}\n"
            f"    replica:\n      type: file\n      path: {json.dumps(str(replica))}\n",
            encoding="utf-8",
        )
        output = self._run(tmp_path, "databases", "-config", str(config), "-json")
        assert json.loads(output) == [{"path": str(database), "replica": "file"}]
        assert not database.exists(), "Listing configuration must not create a database"
        assert not replica.exists(), "Listing configuration must not start replication"
        assert set(tmp_path.iterdir()) == {config}
