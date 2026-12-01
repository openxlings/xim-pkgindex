"""NetBird CLI package: standalone offline version check, no VPN activation."""
import os
import subprocess

import pytest
from tests.lib.xpkg_parser import parse_xpkg
from tests.lib.assertions import (
    assert_required_fields, assert_valid_spec, assert_valid_type,
    assert_no_typos, assert_no_exec_xvm, assert_no_bashrc_modification,
    assert_no_direct_path_modification, assert_uses_new_api,
    assert_xim_add_succeeds, assert_install_succeeds, assert_xvm_registered,
)
from tests.lib.platform_utils import skip_if_not, under_test, xlings_home

PKG = "netbird"
PKG_FILE = "pkgs/n/netbird.lua"
VERSION = "0.84.0"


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
    def test_native_cli_registration(self, meta):
        assert meta.name == PKG
        assert meta.programs == ["netbird"]
        assert 'archs = {"x86_64", "aarch64"}' in meta.raw_content
        assert set(meta.platforms) == {"linux", "macosx", "windows"}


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
    def test_new_api(self):
        assert_uses_new_api(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    @skip_if_not("linux")
    def test_install(self):
        assert_install_succeeds(under_test(PKG, VERSION))
        result = subprocess.run(
            ["xlings", "use", PKG, VERSION],
            capture_output=True, text=True, timeout=30,
        )
        output = result.stdout + result.stderr
        assert result.returncode == 0, f"xlings use failed: {output[:300]}"

class TestVerify:
    @pytest.mark.verify
    @skip_if_not("linux")
    def test_offline_version_command(self):
        subos_root = os.path.join(xlings_home(), "subos")
        subos_names = [os.environ["XLINGS_TEST_SUBOS"]] if os.environ.get("XLINGS_TEST_SUBOS") else []
        subos_names.extend(name for name in ("current", "default") if name not in subos_names)
        for subos in subos_names:
            command = os.path.join(subos_root, subos, "bin", "netbird")
            if os.path.isfile(command):
                break
        else:
            pytest.fail(f"NetBird xvm shim not found in {subos_root}")

        assert_xvm_registered("netbird")
        result = subprocess.run([command, "version"], capture_output=True, text=True, timeout=20)
        output = result.stdout + result.stderr
        assert result.returncode == 0, f"netbird version failed: {output[:300]}"
        assert VERSION in output, f"unexpected NetBird version: {output[:300]}"
