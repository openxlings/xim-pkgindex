"""qjs-wasi: one program of the format `wasm` for every system, started by its runner."""
import os
import re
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

PKG = "qjs-wasi"
PKG_FILE = "pkgs/q/qjs-wasi.lua"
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
    def test_one_file_for_every_system(self, recipe):
        assert len(set(re.findall(r'"([0-9a-f]{64})"', recipe))) == 1
        assert recipe.count("sha256 =") == 3, "one entry each for linux, macosx, windows"

    @pytest.mark.static
    def test_its_runner_is_a_dependency(self, recipe):
        """The runner's constraint is one: what is installed with it, and what starts it."""
        needs = set(re.findall(r'"(xim:wasmtime@[^"]*)"', recipe))
        assert len(needs) == 1 and recipe.count("deps = {") == 3
        assert f'format = "wasm", runner = "{needs.pop()}"' in recipe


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
    def run(self, *words, cwd, env=None):
        return subprocess.run([PROGRAM, *words], capture_output=True, text=True, timeout=120, cwd=cwd,
                              env={**os.environ, **(env or {})})

    @pytest.mark.verify
    def test_it_is_a_program_like_any_other(self, tmp_path):
        """Arguments, output, the status it ends with, the environment, and a file of the directory it is started in."""
        (tmp_path / "said.js").write_text('console.log(scriptArgs.join("|"))', encoding="utf-8")
        said = self.run("said.js", "one", "--two", cwd=tmp_path)
        assert (said.returncode, said.stdout.strip()) == (0, "said.js|one|--two"), said.stderr
        assert self.run("--std", "-e", "std.exit(7)", cwd=tmp_path).returncode == 7
        seen = self.run("--std", "-e", 'print(std.getenv("OF_THE_TEST"))', cwd=tmp_path, env={"OF_THE_TEST": "here"})
        assert seen.stdout.strip() == "here", seen.stderr

    @pytest.mark.verify
    def test_it_reaches_no_file_outside(self, tmp_path):
        (tmp_path / "beside.js").write_text("console.log(1)", encoding="utf-8")
        (tmp_path / "here").mkdir()
        assert self.run("../beside.js", cwd=tmp_path / "here").returncode != 0
