"""OpenFGA portable binaries, isolated lifecycle, and offline CLI smoke tests."""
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

PKG = "openfga"
PKG_FILE = "pkgs/o/openfga.lua"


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
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.system",
            "xim.libxpkg.xvm", "xim.pkgindex.payload", "xim.pkgindex.shell",
            "xim.pkgindex.winpath",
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
def installed_openfga():
    home = Path(xlings_home())
    subos = home / "subos" / os.environ.get("XLINGS_TEST_SUBOS", "current")
    if subos.name == "current" and not subos.is_dir():
        subos = home / "subos" / "default"
    exe = "openfga.exe" if os.name == "nt" else "openfga"
    shim = subos / "bin" / exe
    registry = subos / ".xlings.json"
    payloads = home / "data" / "xpkgs"
    assert_install_succeeds(under_test(PKG), timeout=300)
    try:
        assert shim.is_file(), f"Missing OpenFGA shim: {shim}"
        assert PKG in (json.loads(registry.read_text(encoding="utf-8")).get("workspace") or {})
        binaries = list(payloads.glob(f"*-x-{PKG}/*/{exe}"))
        assert binaries, "Installation must contain the real OpenFGA executable"
        for binary in binaries:
            assert binary.is_file()
            assert (binary.parent / "assets" / "playground" / "index.html").is_file()
        yield shim
    finally:
        assert_uninstall_succeeds(under_test(PKG))
        assert not os.path.lexists(shim), f"OpenFGA shim leaked after uninstall: {shim}"
        assert PKG not in (json.loads(registry.read_text(encoding="utf-8")).get("workspace") or {})
        assert not list(payloads.glob(f"*-x-{PKG}/*/{exe}")), "OpenFGA payload leaked after uninstall"


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self, installed_openfga):
        assert os.access(installed_openfga, os.X_OK)


@pytest.fixture
def openfga(installed_openfga, tmp_path):
    env = {k: v for k, v in os.environ.items() if not k.startswith("OPENFGA_")}
    env.update(HOME=str(tmp_path), USERPROFILE=str(tmp_path), XDG_CONFIG_HOME=str(tmp_path))

    def run(*args):
        result = subprocess.run(
            [str(installed_openfga), *args], cwd=tmp_path, env=env,
            capture_output=True, text=True, encoding="utf-8", timeout=30,
        )
        return result.returncode, result.stdout + result.stderr

    return run


class TestVerify:
    @pytest.mark.verify
    def test_version(self, openfga):
        code, output = openfga("version")
        assert code == 0, output
        expected = os.environ.get("XLINGS_TEST_VERSION", "1.23.0")
        assert f"OpenFGA version `v{expected}`" in output, output

    @pytest.mark.verify
    def test_offline_help(self, openfga, tmp_path):
        code, output = openfga("--help")
        assert code == 0, output
        assert "openfga [command]" in output, output
        assert "validate-models" in output, output
        code, output = openfga("run", "--help")
        assert code == 0, output
        assert "--datastore-engine" in output, output
        assert "--grpc-addr" in output, output
        assert not list(tmp_path.iterdir()), "Offline help must not create user configuration"

    @pytest.mark.verify
    def test_invalid_command_is_rejected(self, openfga):
        code, output = openfga("not-an-openfga-command")
        assert code != 0
        assert "unknown command" in output.lower(), output
