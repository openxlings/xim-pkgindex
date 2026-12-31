"""wasmtime: the runtime, and the runner of the format `wasm`."""
import os
import subprocess

import pytest

from tests.lib.assertions import (
    assert_config_registers_package_name, assert_install_succeeds,
    assert_no_bashrc_modification, assert_no_direct_path_modification,
    assert_no_direct_pkg_manager, assert_no_exec_xvm, assert_no_typos,
    assert_required_fields, assert_uses_new_api, assert_valid_spec,
    assert_valid_type, assert_valid_xvm_node_kinds, assert_xim_add_succeeds,
)
from tests.lib.platform_utils import project_root, subos_bin_dir
from tests.lib.xpkg_parser import parse_xpkg

PKG = "wasmtime"
PKG_FILE = "pkgs/w/wasmtime.lua"
PROGRAM = os.path.join(subos_bin_dir(), PKG + (".exe" if os.name == "nt" else ""))


@pytest.fixture(scope="module")
def recipe():
    with open(os.path.join(project_root(), PKG_FILE), encoding="utf-8") as handle:
        return handle.read()


class TestStatic:
    @pytest.mark.static
    @pytest.mark.parametrize("check", [
        assert_required_fields, assert_valid_spec, assert_valid_type,
        assert_valid_xvm_node_kinds, assert_config_registers_package_name,
    ])
    def test_metadata(self, check):
        check(parse_xpkg(PKG_FILE))

    @pytest.mark.static
    def test_no_typos(self):
        assert_no_typos(PKG_FILE)

    @pytest.mark.static
    def test_a_program_gets_what_a_program_gets(self, recipe):
        """Its name, its arguments, the environment, the network, and the directory it is started in."""
        command = recipe[recipe.index("command = {"):recipe.index("extensions = {")]
        for word in ('"${program}"', '"--argv0=${argv0}"', '"--dir=."', "inherit-env=y", "inherit-network=y"):
            assert command.index(word) < command.index('"${file}"'), f"{word} is the runner's, and stands before the file"


class TestIsolation:
    @pytest.mark.isolation
    @pytest.mark.parametrize("check", [
        assert_no_exec_xvm, assert_no_bashrc_modification, assert_no_direct_path_modification,
        assert_uses_new_api, assert_no_direct_pkg_manager,
    ])
    def test_isolation(self, check):
        check(PKG_FILE)


class TestIndex:
    @pytest.mark.index
    def test_xim_add(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(PKG, timeout=600)


class TestVerify:
    @pytest.mark.verify
    def test_version(self):
        expected = os.environ.get("XLINGS_TEST_VERSION", "52.0.1")
        said = subprocess.run([PROGRAM, "--version"], capture_output=True, text=True, timeout=60)
        assert said.returncode == 0, said.stderr
        assert f"wasmtime {expected}" in said.stdout
