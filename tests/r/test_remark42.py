"""remark42: portable CLI and offline, filesystem-only avatar migration."""
import base64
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

PKG_FILE = "pkgs/r/remark42.lua"
VERSION = "1.18.0"


def native_binary():
    assert os.environ.get("XLINGS_HOME"), "Use an isolated XLINGS_HOME"
    suffix = ".exe" if os.name == "nt" else ""
    for subos in ("current", "default"):
        binary = Path(xlings_home()) / "subos" / subos / "bin" / ("remark42" + suffix)
        if binary.is_file():
            return binary
    pytest.fail("remark42's SubOS shim is missing")


class TestStatic:
    @pytest.mark.static
    def test_metadata(self):
        meta = parse_xpkg(PKG_FILE)
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)
        assert_no_typos(PKG_FILE)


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
        assert os.environ.get("XLINGS_HOME"), "Use an isolated XLINGS_HOME"
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert os.environ.get("XLINGS_HOME"), "Use an isolated XLINGS_HOME"
        assert_install_succeeds(under_test("remark42", VERSION), timeout=120)
        assert native_binary().is_file()


class TestVerify:
    @pytest.mark.verify
    def test_help(self, tmp_path):
        # Upstream prints its version at startup; --version is not supported.
        result = subprocess.run([str(native_binary()), "--help"], cwd=tmp_path,
                                capture_output=True, text=True, timeout=15)
        output = result.stdout + result.stderr
        assert result.returncode == 0, output
        assert f"remark42 v{VERSION}" in output
        assert "Available commands:" in output
        assert "avatar" in output
        assert not list(tmp_path.iterdir()), "Help must not create application data"

    @pytest.mark.verify
    def test_avatar_filesystem_migration(self, tmp_path):
        # Upstream's filesystem store uses Go's reflected CRC64-ECMA, sharding this ID into 24.
        avatar = "0123456789abcdef.image"
        source = tmp_path / "source"
        destination = tmp_path / "destination"
        original = source / "24" / avatar
        original.parent.mkdir(parents=True)
        image = base64.b64decode(
            "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+aX1sAAAAASUVORK5CYII="
        )
        original.write_bytes(image)
        env = dict(os.environ)
        for key in ("TYPE", "URI", "RESIZE", "FS_PATH", "BOLT_FILE"):
            env.pop(key, None)
        result = subprocess.run([
            str(native_binary()), "--url=http://127.0.0.1:8080", "--secret=offline-test-only",
            "avatar", "--src.type=fs", f"--src.fs.path={source}",
            "--dst.type=fs", f"--dst.fs.path={destination}",
        ], cwd=tmp_path, env=env, capture_output=True, text=True, timeout=15)
        output = result.stdout + result.stderr
        assert result.returncode == 0, output
        assert "migrated avatars = 1" in output
        migrated = list(destination.rglob("*.image"))
        assert len(migrated) == 1
        assert migrated[0].read_bytes() == image
        assert original.read_bytes() == image
        assert {p.name for p in tmp_path.iterdir()} == {"source", "destination"}
