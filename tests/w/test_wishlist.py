"""Wishlist registration, isolation and non-interactive configuration checks."""
import os
from pathlib import Path
import re
import subprocess
import sys

import pytest

from tests.lib.assertions import (
    assert_config_registers_package_name,
    assert_install_succeeds,
    assert_no_bashrc_modification,
    assert_no_direct_path_modification,
    assert_no_direct_pkg_manager,
    assert_no_exec_xvm,
    assert_required_fields,
    assert_uses_new_api,
    assert_valid_spec,
    assert_valid_type,
    assert_valid_xvm_node_kinds,
    assert_xim_add_succeeds,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "wishlist"
PKG_FILE = "pkgs/w/wishlist.lua"


def _shim():
    subos = os.environ.get("XLINGS_TEST_SUBOS", "default")
    suffix = ".exe" if os.name == "nt" else ""
    shim = Path(xlings_home()) / "subos" / subos / "bin" / (PKG + suffix)
    assert shim.is_file(), f"Wishlist shim missing: {shim}"
    return str(shim)


@pytest.fixture
def isolated_env(tmp_path):
    env = os.environ.copy()
    for name in list(env):
        if name.startswith("TAILSCALE_") or name == "SSH_AUTH_SOCK":
            env.pop(name)
    for name, directory in {
        "HOME": tmp_path / "home",
        "USERPROFILE": tmp_path / "home",
        "XDG_CONFIG_HOME": tmp_path / "config",
        "XDG_CACHE_HOME": tmp_path / "cache",
        "APPDATA": tmp_path / "config",
        "LOCALAPPDATA": tmp_path / "cache",
    }.items():
        directory.mkdir(exist_ok=True)
        env[name] = str(directory)
    if sys.platform == "darwin":
        # Go's os.UserCacheDir ignores XDG_CACHE_HOME on macOS.
        (Path(env["HOME"]) / "Library" / "Caches").mkdir(parents=True)
    return env


class TestStatic:
    @pytest.mark.static
    def test_metadata(self):
        meta = parse_xpkg(PKG_FILE)
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert meta.spec == "2"
        assert_valid_type(meta)
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)
        assert set(meta.platforms) >= {"linux", "macosx", "windows"}

    @pytest.mark.static
    def test_supported_hook_api(self):
        meta = parse_xpkg(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        assert set(meta.imports) == {
            "xim.libxpkg.pkginfo", "xim.libxpkg.xvm", "xim.pkgindex.payload",
        }
        assert not re.search(
            r"\b(?:path\.|is_host\(|os\.(?:host|arch|curdir|execv)\(|raise\()",
            meta.raw_content,
        )


class TestIsolation:
    @pytest.mark.isolation
    def test_no_host_environment_changes(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)


class TestIndex:
    @pytest.mark.index
    def test_registration(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test(PKG))


class TestVerify:
    @pytest.mark.verify
    def test_version_and_help(self, tmp_path, isolated_env):
        version = subprocess.run(
            [_shim(), "--version"], cwd=tmp_path, env=isolated_env,
            capture_output=True, text=True, timeout=15,
        )
        assert version.returncode == 0, version.stdout + version.stderr
        assert re.search(r"wishlist version v?\d+\.\d+\.\d+", version.stdout)
        help_result = subprocess.run(
            [_shim(), "--help"], cwd=tmp_path, env=isolated_env,
            capture_output=True, text=True, timeout=15,
        )
        assert help_result.returncode == 0, help_result.stderr
        assert "--config" in help_result.stdout
        assert "serve" in help_result.stdout
        assert not (tmp_path / ".wishlist").exists()

    @pytest.mark.verify
    @pytest.mark.parametrize("malformed", [False, True])
    def test_temporary_config_errors_without_connecting(self, tmp_path, isolated_env, malformed):
        config = tmp_path / "endpoints.yaml"
        content = "endpoints: [\n" if malformed else "endpoints: []\n"
        config.write_text(content, encoding="utf-8")
        result = subprocess.run(
            [_shim(), "--config", str(config), "missing-endpoint"],
            cwd=tmp_path, env=isolated_env, capture_output=True, text=True, timeout=15,
        )
        assert result.returncode != 0
        output = result.stdout + result.stderr
        expected = "failed to parse config" if malformed else 'invalid endpoint name: "missing-endpoint"'
        assert expected in output, output
        assert config.read_text(encoding="utf-8") == content
        assert not (tmp_path / ".wishlist").exists()
        assert not (Path(isolated_env["HOME"]) / ".ssh").exists()
