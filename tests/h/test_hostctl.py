"""Tests for the hostctl xpkg."""
import os
from pathlib import Path
import re
import subprocess

import pytest
from tests.lib.assertions import (
    assert_config_registers_package_name,
    assert_no_bashrc_modification,
    assert_no_direct_path_modification,
    assert_no_exec_xvm,
    assert_no_typos,
    assert_required_fields,
    assert_uses_new_api,
    assert_valid_spec,
    assert_valid_type,
    assert_valid_xvm_node_kinds,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xlings_client import XlingsClient
from tests.lib.xpkg_parser import parse_xpkg

PKG = "hostctl"
PKG_FILE = "pkgs/h/hostctl.lua"
VERSION = "1.1.4"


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
    def test_config_registers_package(self, meta):
        assert_config_registers_package_name(meta)

    @pytest.mark.static
    def test_valid_xvm_node_kinds(self, meta):
        assert_valid_xvm_node_kinds(meta)

    @pytest.mark.static
    def test_no_typos(self):
        assert_no_typos(PKG_FILE)



class TestIndex:
    @pytest.mark.index
    def test_xim_add(self):
        recipe = Path(__file__).resolve().parents[2] / PKG_FILE
        success, output = XlingsClient.xim_add_xpkg(str(recipe))
        assert success, output


class TestIsolation:
    @pytest.mark.isolation
    def test_no_exec_xvm(self):
        assert_no_exec_xvm(PKG_FILE)

    @pytest.mark.isolation
    def test_no_bashrc_modification(self):
        assert_no_bashrc_modification(PKG_FILE)

    @pytest.mark.isolation
    def test_no_direct_path_modification(self):
        assert_no_direct_path_modification(PKG_FILE)

    @pytest.mark.isolation
    def test_uses_new_api(self):
        assert_uses_new_api(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        target = under_test(PKG)
        success, output = XlingsClient.install(target, timeout=180)
        assert success, output


def hostctl_shim():
    executable = "hostctl.exe" if os.name == "nt" else "hostctl"
    subos = os.environ.get("XLINGS_TEST_SUBOS", "current")
    bindir = Path(xlings_home()) / "subos" / subos / "bin"
    if not bindir.is_dir() and subos == "current":
        bindir = Path(xlings_home()) / "subos" / "default" / "bin"
    shim = bindir / executable
    assert shim.is_file(), f"Missing installed shim: {shim}"
    return shim


def run_hostctl(*args):
    result = subprocess.run(
        [str(hostctl_shim()), *args],
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
        timeout=30,
    )
    output = result.stdout + result.stderr
    assert result.returncode == 0, output
    return output


class TestVerify:
    @pytest.mark.verify
    def test_version(self):
        output = run_hostctl("--version")
        assert re.search(rf"\b{re.escape(VERSION)}\b", output), output

    @pytest.mark.verify
    def test_profile_workflow_uses_throwaway_hosts_file(self, tmp_path):
        hosts = tmp_path / "hosts"
        baseline = "127.0.0.1 localhost\n::1 localhost\n"
        hosts.write_text(baseline, encoding="utf-8")

        if os.name == "nt":
            system_hosts = (
                Path(os.environ.get("SystemRoot", "C:/Windows"))
                / "System32" / "drivers" / "etc" / "hosts"
            )
        else:
            system_hosts = Path("/etc/hosts")
        assert os.path.normcase(str(hosts.resolve())) != os.path.normcase(str(system_hosts.resolve()))

        profile = f"test-hostctl-{os.getpid()}"
        domain = f"hostctl-{os.getpid()}.invalid"
        run_hostctl(
            "--host-file", str(hosts), "--no-color",
            "add", "domains", profile, domain, "--ip", "192.0.2.17",
        )
        listed = run_hostctl(
            "--host-file", str(hosts), "--no-color", "--out", "raw",
            "list", profile,
        )
        assert profile in listed
        assert domain in listed
        contents = hosts.read_text(encoding="utf-8")
        assert "192.0.2.17 " + domain in contents
        assert contents.startswith(baseline)

        run_hostctl("--host-file", str(hosts), "--no-color", "remove", profile)
        contents = hosts.read_text(encoding="utf-8")
        assert profile not in contents
        assert domain not in contents
        assert contents.startswith(baseline)
