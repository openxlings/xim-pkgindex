"""Nebula overlay networking commands and offline certificate tools."""
import os
import subprocess
import tempfile

import pytest
from tests.lib.xpkg_parser import parse_xpkg
from tests.lib.assertions import (
    assert_required_fields, assert_valid_spec, assert_valid_type,
    assert_no_typos, assert_no_exec_xvm, assert_no_bashrc_modification,
    assert_no_direct_path_modification, assert_uses_new_api,
    assert_xim_add_succeeds, assert_install_succeeds,
    assert_xvm_registered,
)
from tests.lib.platform_utils import skip_if_not, under_test, xlings_home

PKG = "nebula"
PKG_FILE = "pkgs/n/nebula.lua"
VERSION = "1.12.0"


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
    def test_dual_command_registration(self):
        source = open(PKG_FILE, encoding="utf-8").read()
        assert 'programs = {"nebula", "nebula-cert"}' in source
        assert 'xvm.add("nebula", { bindir = bindir })' in source
        assert 'xvm.add("nebula-cert", { bindir = bindir })' in source
        assert 'xvm.remove("nebula-cert")' in source
        assert 'xvm.remove("nebula")' in source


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
    def test_both_xvm_commands_execute(self):
        bins = os.path.join(xlings_home(), "subos")
        subos_names = [os.environ["XLINGS_TEST_SUBOS"]] if os.environ.get("XLINGS_TEST_SUBOS") else []
        subos_names.extend(name for name in ("current", "default") if name not in subos_names)
        for subos in subos_names:
            bindir = os.path.join(bins, subos, "bin")
            if all(os.path.isfile(os.path.join(bindir, name)) for name in ("nebula", "nebula-cert")):
                break
        else:
            pytest.fail(f"nebula xvm shims not found in {bins}")

        for name in ("nebula", "nebula-cert"):
            assert_xvm_registered(name)
            result = subprocess.run(
                [os.path.join(bindir, name), "--version"],
                capture_output=True, text=True, timeout=20,
            )
            output = result.stdout + result.stderr
            assert result.returncode == 0, f"{name} --version failed: {output[:300]}"
            assert VERSION in output, f"{name} version mismatch: {output[:300]}"

    @pytest.mark.verify
    @skip_if_not("linux")
    def test_offline_certificate_workflow(self):
        bins = os.path.join(xlings_home(), "subos")
        subos_names = [os.environ["XLINGS_TEST_SUBOS"]] if os.environ.get("XLINGS_TEST_SUBOS") else []
        subos_names.extend(name for name in ("current", "default") if name not in subos_names)
        for subos in subos_names:
            cert = os.path.join(bins, subos, "bin", "nebula-cert")
            if os.path.isfile(cert):
                break
        else:
            pytest.fail(f"nebula-cert xvm shim not found in {bins}")

        with tempfile.TemporaryDirectory(prefix="nebula-cert-") as work:
            commands = [
                [cert, "ca", "-name", "test-ca", "-duration", "24h", "-out-crt", "ca.crt", "-out-key", "ca.key"],
                [cert, "sign", "-name", "test-host", "-ip", "10.20.30.1/24", "-ca-crt", "ca.crt", "-ca-key", "ca.key", "-out-crt", "host.crt", "-out-key", "host.key"],
            ]
            for command in commands:
                result = subprocess.run(command, cwd=work, capture_output=True, text=True, timeout=20)
                output = result.stdout + result.stderr
                assert result.returncode == 0, f"{' '.join(command)} failed: {output[:300]}"

            result = subprocess.run(
                [cert, "print", "-path", "host.crt"],
                cwd=work, capture_output=True, text=True, timeout=20,
            )
            output = result.stdout + result.stderr
            assert result.returncode == 0, f"nebula-cert print failed: {output[:300]}"
            assert '"name": "test-host"' in output
            for filename in ("ca.crt", "ca.key", "host.crt", "host.key"):
                assert os.path.isfile(os.path.join(work, filename)), f"missing generated {filename}"
