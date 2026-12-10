"""Tests for the Gitea package recipe."""
import os
import subprocess
from pathlib import Path

import pytest

from tests.lib.assertions import (
    assert_no_bashrc_modification, assert_no_direct_path_modification,
    assert_no_exec_xvm, assert_required_fields, assert_uses_new_api,
    assert_valid_spec, assert_valid_type,
)
from tests.lib.platform_utils import (
    current_platform, project_root, under_test, xlings_home,
)
from tests.lib.xlings_client import XlingsClient
from tests.lib.xpkg_parser import parse_xpkg
from tests.lib.xvm_client import XvmClient

PKG = "gitea"
VERSION = "28.4.0"
PKG_FILE = "pkgs/g/gitea.lua"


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
    def test_platforms_match_closed_git_runtime(self, meta):
        assert set(meta.platforms) == {"linux", "windows"}

    @pytest.mark.static
    def test_lifecycle_hooks(self, meta):
        assert meta.has_install and meta.has_installed
        assert meta.has_config and meta.has_uninstall


class TestIsolation:
    @pytest.mark.isolation
    def test_no_exec_xvm(self):
        assert_no_exec_xvm(PKG_FILE)

    @pytest.mark.isolation
    def test_no_bashrc(self):
        assert_no_bashrc_modification(PKG_FILE)

    @pytest.mark.isolation
    def test_no_direct_path_modification(self):
        assert_no_direct_path_modification(PKG_FILE)

    @pytest.mark.isolation
    def test_new_api(self):
        assert_uses_new_api(PKG_FILE)


class TestIndex:
    @pytest.mark.index
    def test_xim_add_succeeds(self):
        ok, out = XlingsClient.xim_add_xpkg(
            os.path.join(project_root(), PKG_FILE)
        )
        assert ok, f"xlings config --add-xpkg failed: {out}"


@pytest.fixture(scope="module")
def installed_gitea():
    """Install afresh in the selected SubOS; the preceding CI job uninstalls it."""
    recipe = os.path.join(project_root(), PKG_FILE)
    ok, out = XlingsClient.xim_add_xpkg(recipe)
    assert ok, f"Could not register the recipe under test: {out}"

    target = under_test(PKG, VERSION)
    namespace = target.split(":", 1)[0]
    suffix = ".exe" if current_platform() == "windows" else ""
    package_dir = Path(xlings_home()) / "data" / "xpkgs" / f"{namespace}-x-{PKG}" / VERSION
    executable = package_dir / (PKG + suffix)
    XlingsClient.remove(target)
    ok, out = XlingsClient.install(target, timeout=600)
    assert ok, f"Gitea installation failed: {out[-500:]}"

    subos = os.environ.get("XLINGS_TEST_SUBOS", "current")
    shim_dir = Path(xlings_home()) / "subos" / subos / "bin"
    shim = shim_dir / (PKG + suffix)
    try:
        yield executable
    finally:
        removed, remove_out = XlingsClient.remove(target)
        assert removed, f"Gitea uninstall failed: {remove_out[-500:]}"
        assert XvmClient.info(PKG) is None, "Gitea remained registered after uninstall"
        assert not executable.exists(), f"Gitea payload remained after uninstall: {executable}"
        if shim_dir.is_dir():
            assert not shim.exists(), f"Gitea shim remained after uninstall: {shim}"


class TestLifecycle:
    @pytest.mark.lifecycle
    @pytest.mark.skipif(current_platform() != "linux", reason="install validation runs on Linux")
    def test_install_and_xvm_registration(self, installed_gitea):
        assert installed_gitea.is_file(), f"Gitea executable missing: {installed_gitea}"
        assert XvmClient.is_registered(PKG)


class TestVerify:
    @pytest.mark.verify
    @pytest.mark.skipif(current_platform() != "linux", reason="offline CLI validation runs on Linux")
    def test_version_and_offline_secret_generation(self, installed_gitea):
        version = subprocess.run(
            [str(installed_gitea), "--version"],
            capture_output=True, text=True, timeout=30,
        )
        version_output = version.stdout + version.stderr
        assert version.returncode == 0, version_output
        assert VERSION in version_output, version_output

        secret = subprocess.run(
            [str(installed_gitea), "generate", "secret", "JWT_SECRET"],
            capture_output=True, text=True, timeout=30,
            cwd=xlings_home(),
        )
        secret_output = (secret.stdout + secret.stderr).strip()
        assert secret.returncode == 0, secret_output
        assert len(secret_output) >= 32, f"Gitea did not generate a JWT secret: {secret_output!r}"
