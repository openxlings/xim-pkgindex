"""Package contracts and deterministic, token-free offline zizmor audits."""
import json
import os
from pathlib import Path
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
    assert_uses_new_api,
    assert_valid_spec,
    assert_valid_type,
    assert_valid_xvm_node_kinds,
    assert_xim_add_succeeds,
    assert_xvm_registered,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "zizmor"
VERSION = "1.33.1"
PKG_FILE = "pkgs/z/zizmor.lua"
WORKFLOW = """name: fixture
on: push
permissions: read-all
jobs:
  test:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
"""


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
    def test_hooks(self, meta):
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
    assert_xvm_registered(PKG)
    home = Path(xlings_home())
    exe = "zizmor.exe" if os.name == "nt" else "zizmor"
    namespace = name.split(":", 1)[0]
    payload = home / "data" / "xpkgs" / f"{namespace}-x-{PKG}" / VERSION / exe
    assert payload.is_file(), f"missing installed payload: {payload}"
    subos = os.environ.get("XLINGS_TEST_SUBOS", "current")
    shim = home / "subos" / subos / "bin" / exe
    assert shim.is_file(), f"missing xvm shim: {shim}"
    return str(shim)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_installed_payload_and_shim(self, installed_binary):
        result = subprocess.run(
            [installed_binary, "--version"], capture_output=True, text=True, timeout=15,
        )
        assert result.returncode == 0, result.stderr
        assert result.stdout.strip() == f"zizmor {VERSION}"


class TestVerify:
    @pytest.mark.verify
    @pytest.mark.parametrize("safe", [False, True], ids=["findings", "remediated"])
    def test_offline_workflow(self, installed_binary, tmp_path, safe):
        workflow = WORKFLOW
        if safe:
            workflow = workflow.replace(
                "actions/checkout@v4",
                "actions/checkout@11bd71901bbe5b1630ceea73d27597364c9af683\n"
                "        with:\n          persist-credentials: false",
            )
        env = os.environ.copy()
        for key in ("GH_TOKEN", "GITHUB_TOKEN", "ZIZMOR_GITHUB_TOKEN"):
            env.pop(key, None)
        env.update({
            "HOME": str(tmp_path),
            "USERPROFILE": str(tmp_path),
            "XDG_CACHE_HOME": str(tmp_path / "cache"),
            "XDG_CONFIG_HOME": str(tmp_path / "config"),
        })
        result = subprocess.run(
            [installed_binary, "--offline", "--no-config", "--no-progress",
             "--cache-dir", str(tmp_path / "cache"), "--format", "json", "-"],
            input=workflow, text=True, capture_output=True, timeout=20,
            cwd=tmp_path, env=env,
        )
        assert result.returncode == (0 if safe else 14), result.stderr
        findings = json.loads(result.stdout)
        assert {item["ident"] for item in findings} == (
            set() if safe else {"artipacked", "unpinned-uses"}
        )
        assert all(not item["ignored"] for item in findings)
