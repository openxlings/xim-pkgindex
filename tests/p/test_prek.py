"""prek package contracts and offline, repository-local hook execution."""
import json
import os
from pathlib import Path
import subprocess
import sys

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
    assert_xvm_registered,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "prek"
VERSION = "0.6.0"
PKG_FILE = "pkgs/p/prek.lua"


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_metadata(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert meta.spec == "2"
        assert_valid_type(meta)

    @pytest.mark.static
    def test_registration_contract(self, meta):
        assert_no_typos(PKG_FILE)
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)


class TestIsolation:
    @pytest.mark.isolation
    @pytest.mark.parametrize("check", [
        assert_uses_new_api,
        assert_no_bashrc_modification,
        assert_no_direct_path_modification,
        assert_no_direct_pkg_manager,
        assert_no_exec_xvm,
    ])
    def test_isolation(self, check):
        check(PKG_FILE)


class TestIndex:
    @pytest.mark.index
    def test_registration(self):
        assert_xim_add_succeeds(PKG_FILE)


@pytest.fixture(scope="module")
def installed_binary():
    name = under_test(PKG, VERSION)
    assert_install_succeeds(name)
    try:
        assert_xvm_registered(PKG)
        home = Path(xlings_home())
        exe = "prek.exe" if os.name == "nt" else "prek"
        namespace = name.split(":", 1)[0]
        payload = home / "data" / "xpkgs" / f"{namespace}-x-{PKG}" / VERSION / exe
        assert payload.is_file(), f"missing installed CLI: {payload}"
        if os.name == "nt":
            runtime = payload.with_name("vcruntime140.dll")
            assert runtime.is_file(), f"missing app-local Windows runtime: {runtime}"
        subos = os.environ.get("XLINGS_TEST_SUBOS", "current")
        shim = home / "subos" / subos / "bin" / exe
        assert shim.is_file(), f"missing xvm shim: {shim}"
        yield str(shim)
    finally:
        assert_uninstall_succeeds(name)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_version(self, installed_binary):
        result = subprocess.run(
            [installed_binary, "--version"], capture_output=True, text=True, timeout=15,
        )
        assert result.returncode == 0, result.stderr
        assert result.stdout.strip() == f"prek {VERSION}"


class TestVerify:
    @pytest.mark.verify
    @pytest.mark.parametrize("hook_status", [0, 1])
    def test_local_hook_status_without_installing_git_hooks(self, installed_binary, tmp_path, hook_status):
        subprocess.run(["git", "init", str(tmp_path)], check=True, capture_output=True)
        (tmp_path / "sample.txt").write_text("fixture\n", encoding="utf-8")
        (tmp_path / "hook.py").write_text(
            "from pathlib import Path\n"
            "Path('hook-ran').write_text('executed', encoding='utf-8')\n"
            f"raise SystemExit({hook_status})\n",
            encoding="utf-8",
        )
        config = {"repos": [{"repo": "local", "hooks": [{
            "id": "offline-fixture",
            "name": "offline fixture",
            "language": "system",
            "entry": f'"{sys.executable}" hook.py',
            "pass_filenames": False,
            "always_run": True,
        }]}]}
        (tmp_path / ".pre-commit-config.yaml").write_text(json.dumps(config), encoding="utf-8")
        subprocess.run(["git", "add", "."], cwd=tmp_path, check=True, capture_output=True)
        hooks = tmp_path / ".git" / "hooks"
        before = {p.name: p.read_bytes() for p in hooks.iterdir() if p.is_file()}
        result = subprocess.run(
            [installed_binary, "run", "--all-files"], cwd=tmp_path,
            env={**os.environ, "PREK_HOME": str(tmp_path / "prek-cache"), "NO_COLOR": "1"},
            capture_output=True, text=True, timeout=30,
        )
        assert result.returncode == hook_status, result.stdout + result.stderr
        assert (tmp_path / "hook-ran").read_text(encoding="utf-8") == "executed"
        assert {p.name: p.read_bytes() for p in hooks.iterdir() if p.is_file()} == before
