"""Tests for the official Thanos CLI package."""
import os
import platform
import re
import shutil
import subprocess
from pathlib import Path

import pytest

from tests.lib.assertions import (
    assert_no_bashrc_modification,
    assert_no_direct_path_modification,
    assert_no_direct_pkg_manager,
    assert_no_exec_xvm,
    assert_required_fields,
    assert_uses_new_api,
    assert_valid_spec,
    assert_valid_type,
    assert_xim_add_succeeds,
)
from tests.lib.platform_utils import project_root, under_test, xlings_home
from tests.lib.xlings_client import XlingsClient
from tests.lib.xpkg_parser import parse_xpkg
from tests.lib.xvm_client import XvmClient

PKG = "thanos"
PKG_FILE = "pkgs/t/thanos.lua"
VERSION = "0.42.5"
ROOT = Path(project_root())
_HOST_ARCH = platform.machine().lower()
_HOST_SUPPORTED = (
    platform.system() in ("Linux", "Darwin")
    and _HOST_ARCH in ("x86_64", "amd64", "aarch64", "arm64")
) or (
    platform.system() == "Windows"
    and _HOST_ARCH in ("x86_64", "amd64")
)
SUPPORTED = pytest.mark.skipif(
    not _HOST_SUPPORTED,
    reason="Thanos provides Linux/macOS x86_64 and aarch64, and Windows x86_64 builds",
)


def _run(binary, *args, timeout=60):
    return subprocess.run(
        [str(binary), *map(str, args)], capture_output=True, text=True, timeout=timeout,
    )


class TestStatic:
    @pytest.mark.static
    def test_metadata_and_platform_matrix(self):
        meta = parse_xpkg(PKG_FILE)
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert meta.name == PKG
        assert meta.spec == "2"
        assert meta.programs == ["thanos"]
        assert set(meta.platforms) == {"linux", "macosx", "windows"}

    @pytest.mark.static
    def test_release_resources_cover_native_builds_with_hashes(self):
        source = (ROOT / PKG_FILE).read_text(encoding="utf-8")
        assert 'source = "https://github.com/thanos-io/thanos/releases"' in source
        assert 'ref = "0.42.5"' in source
        assert source.count('sha256 = {') == 3
        hashes = re.findall(r'^\s+(?:x86_64|aarch64) = "([0-9a-f]{64})",$', source, re.MULTILINE)
        assert len(hashes) == 5
        for platform_name, arch in (
            ("linux", "amd64"), ("linux", "arm64"),
            ("darwin", "amd64"), ("darwin", "arm64"),
            ("windows", "amd64"),
        ):
            assert f"thanos-${{version}}.{platform_name}-{arch}.tar.gz" in source
        assert 'payload.require(executable_files())' in source
        assert 'payload.present(executable_files())' in source


class TestIsolation:
    @pytest.mark.isolation
    def test_uses_subos_api_without_host_mutations(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)


class TestIndex:
    @pytest.mark.index
    def test_register_and_search(self):
        assert_xim_add_succeeds(PKG_FILE)
        result = subprocess.run(
            ["xlings", "search", under_test(PKG), "--agent"],
            capture_output=True, text=True, timeout=45,
        )
        assert result.returncode == 0, result.stdout + result.stderr
        assert PKG in result.stdout


@pytest.fixture(scope="module")
def installed_thanos():
    home = Path(xlings_home())
    local_index = home / "data" / "xim-pkgindex-local"
    # Local recipe registrations need the actual helper implementation rather than
    # libxpkg's permissive unknown-module import proxy.
    shutil.copytree(ROOT / "libs", local_index / "libs", dirs_exist_ok=True)
    assert_xim_add_succeeds(PKG_FILE)
    target = under_test(PKG, VERSION)
    ok, output = XlingsClient.install(target, timeout=360)
    assert ok, f"Thanos install failed: {output[-2000:]}"

    suffix = ".exe" if os.name == "nt" else ""
    shim = home / "subos" / os.environ.get("XLINGS_TEST_SUBOS", "default") / "bin" / ("thanos" + suffix)
    package_dir = home / "data" / "xpkgs" / (target.split(":", 1)[0] + "-x-thanos") / VERSION
    try:
        assert shim.is_file(), f"Missing thanos xvm shim: {shim}"
        assert XvmClient.is_registered("thanos"), "Missing thanos xvm registration"
        assert (package_dir / ("thanos" + suffix)).is_file(), "Missing Thanos executable payload"
        yield shim
    finally:
        ok, output = XlingsClient.remove(target, timeout=120)
        assert ok, f"Thanos uninstall failed: {output[-2000:]}"
        assert not shim.exists() and not shim.is_symlink(), f"Uninstall left shim {shim}"
        assert not package_dir.exists(), f"Uninstall left payload at {package_dir}"
        assert not XvmClient.is_registered("thanos"), "Uninstall left thanos registration"


@SUPPORTED
class TestLifecycle:
    @pytest.mark.lifecycle
    def test_binary_reports_installed_version(self, installed_thanos):
        result = _run(installed_thanos, "--version")
        assert result.returncode == 0, result.stdout + result.stderr
        assert VERSION in result.stdout + result.stderr


@SUPPORTED
class TestVerify:
    @pytest.mark.verify
    def test_rules_check_validates_local_file_without_server(self, installed_thanos, tmp_path):
        rules = tmp_path / "alerts.yml"
        rules.write_text(
            "groups:\n"
            "  - name: package-test\n"
            "    interval: 1m\n"
            "    rules:\n"
            "      - alert: InstanceUnavailable\n"
            "        expr: up == 0\n"
            "        for: 5m\n"
            "        labels:\n"
            "          severity: warning\n",
            encoding="utf-8",
        )
        result = _run(installed_thanos, "tools", "rules-check", f"--rules={rules}")
        assert result.returncode == 0, result.stdout + result.stderr

    @pytest.mark.verify
    def test_rules_check_rejects_invalid_local_file(self, installed_thanos, tmp_path):
        rules = tmp_path / "broken.yml"
        rules.write_text("groups: [\n", encoding="utf-8")
        result = _run(installed_thanos, "tools", "rules-check", f"--rules={rules}")
        assert result.returncode != 0, result.stdout + result.stderr
        assert "error" in (result.stdout + result.stderr).lower()
