"""Official Prometheus Alertmanager package and its offline amtool validator."""
import os
import platform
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

PKG = "alertmanager"
PKG_FILE = "pkgs/a/alertmanager.lua"
VERSION = "0.35.1"
ROOT = Path(project_root())
SUPPORTED = pytest.mark.skipif(
    platform.system() not in ("Linux", "Darwin", "Windows")
    or platform.machine().lower() not in ("x86_64", "amd64", "aarch64", "arm64"),
    reason="Alertmanager upstream provides Linux, macOS and Windows x86_64/aarch64 builds",
)


def _run(binary, *args, timeout=30):
    result = subprocess.run(
        [str(binary), *map(str, args)], capture_output=True, text=True, timeout=timeout,
    )
    return result


class TestStatic:
    @pytest.mark.static
    def test_metadata_and_supported_programs(self):
        meta = parse_xpkg(PKG_FILE)
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert meta.name == PKG
        assert meta.programs == ["alertmanager", "amtool"]
        assert set(meta.platforms) == {"linux", "macosx", "windows"}
        assert meta.raw_content.count("x86_64 = \"") >= 6
        assert meta.raw_content.count("aarch64 = \"") >= 6
        assert meta.raw_content.count("sha256 = {") == 3

    @pytest.mark.static
    def test_hooks_cover_both_binaries_and_distribution_extras(self):
        source = (ROOT / PKG_FILE).read_text(encoding="utf-8")
        for file in ('"alertmanager"', '"amtool"', '"LICENSE"', '"NOTICE"', '"alertmanager.yml"'):
            assert file in source
        assert 'xvm.add(program' in source
        assert 'xvm.remove(program)' in source
        assert 'payload.require(required_files())' in source
        assert 'payload.present(required_files())' in source


class TestIsolation:
    @pytest.mark.isolation
    def test_uses_subos_api_without_host_mutations(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)


@SUPPORTED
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
def installed_alertmanager():
    home = Path(xlings_home())
    local_index = home / "data" / "xim-pkgindex-local"
    # Local recipes must receive the real shared payload helper, not libxpkg's
    # permissive unknown-module stub.
    shutil.copytree(ROOT / "libs", local_index / "libs", dirs_exist_ok=True)
    assert_xim_add_succeeds(PKG_FILE)
    target = under_test(PKG, VERSION)
    ok, output = XlingsClient.install(target, timeout=360)
    assert ok, f"Alertmanager install failed: {output[-2000:]}"

    subos = os.environ.get("XLINGS_TEST_SUBOS", "default")
    bindir = home / "subos" / subos / "bin"
    extension = ".exe" if os.name == "nt" else ""
    alertmanager = bindir / ("alertmanager" + extension)
    amtool = bindir / ("amtool" + extension)
    package_dir = home / "data" / "xpkgs" / (target.split(":", 1)[0] + "-x-alertmanager") / VERSION
    try:
        for program, shim in (("alertmanager", alertmanager), ("amtool", amtool)):
            assert shim.is_file(), f"Missing {program} xvm shim: {shim}"
            assert XvmClient.is_registered(program), f"Missing xvm registration for {program}"
            assert (package_dir / (program + extension)).is_file(), f"Missing {program} payload"
        for extra in ("alertmanager.yml", "LICENSE", "NOTICE"):
            assert (package_dir / extra).is_file(), f"Missing bundled {extra}"
        yield alertmanager, amtool
    finally:
        ok, output = XlingsClient.remove(target, timeout=120)
        assert ok, f"Alertmanager uninstall failed: {output[-2000:]}"
        for shim in (alertmanager, amtool):
            assert not shim.exists() and not shim.is_symlink(), f"Uninstall left shim {shim}"
        assert not package_dir.exists(), f"Uninstall left payload at {package_dir}"
        for program in ("alertmanager", "amtool"):
            assert not XvmClient.is_registered(program), f"Uninstall left registration for {program}"


@SUPPORTED
class TestLifecycle:
    @pytest.mark.lifecycle
    def test_binaries_report_installed_version(self, installed_alertmanager):
        alertmanager, amtool = installed_alertmanager
        for binary in (alertmanager, amtool):
            result = _run(binary, "--version")
            assert result.returncode == 0, result.stdout + result.stderr
            assert VERSION in result.stdout + result.stderr


@SUPPORTED
class TestVerify:
    @pytest.mark.verify
    def test_amtool_checks_a_valid_config_offline(self, installed_alertmanager, tmp_path):
        _, amtool = installed_alertmanager
        config = tmp_path / "alertmanager.yml"
        config.write_text(
            "global:\n"
            "  resolve_timeout: 5m\n"
            "route:\n"
            "  receiver: default\n"
            "receivers:\n"
            "  - name: default\n",
            encoding="utf-8",
        )
        result = _run(amtool, "check-config", config)
        assert result.returncode == 0, result.stdout + result.stderr
        assert "SUCCESS" in result.stdout + result.stderr
