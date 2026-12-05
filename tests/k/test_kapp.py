"""kapp package checks and cluster-free YAML operations through its xvm shim."""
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

PKG = "kapp"
PKG_FILE = "pkgs/k/kapp.lua"
VERSION = "0.66.2"


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


@pytest.fixture(scope="module")
def kapp():
    subos = Path(xlings_home()) / "subos"
    selected = os.environ.get("XLINGS_TEST_SUBOS")
    candidates = [subos / selected] if selected else [subos / "current", subos / "default"]
    names = ("kapp.exe", "kapp") if os.name == "nt" else ("kapp",)
    for root in candidates:
        for name in names:
            shim = root / "bin" / name
            if shim.is_file():
                return str(shim)
    pytest.fail(f"kapp shim missing in {candidates}")


def run(kapp, *args, input=None):
    return subprocess.run(
        [kapp, *args], input=input, capture_output=True, text=True, timeout=20,
        env={**os.environ, "KAPP_KUBECONFIG_YAML": "{}"},
    )


class TestStatic:
    @pytest.mark.static
    def test_metadata(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)
        assert_no_typos(PKG_FILE)


class TestIsolation:
    @pytest.mark.isolation
    def test_isolation(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)


class TestIndex:
    @pytest.mark.index
    def test_register(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        assert_install_succeeds(under_test(PKG, version), timeout=300)


class TestVerify:
    @pytest.mark.verify
    def test_version(self, kapp):
        result = run(kapp, "version")
        assert result.returncode == 0, result.stdout + result.stderr
        assert os.environ.get("XLINGS_TEST_VERSION", VERSION) in result.stdout

    @pytest.mark.verify
    def test_registered(self):
        assert_xvm_registered(PKG)

    @pytest.mark.verify
    def test_inspect_filters_local_yaml(self, kapp):
        manifest = (
            "apiVersion: v1\nkind: ConfigMap\nmetadata:\n  name: keep-me\n"
            "data:\n  message: offline-value\n---\n"
            "apiVersion: v1\nkind: Secret\nmetadata:\n  name: omit-me\n"
            "stringData:\n  password: not-selected\n"
        )
        result = run(kapp, "tools", "inspect", "-f", "-", "--raw",
                     "--filter-kind", "ConfigMap", input=manifest)
        assert result.returncode == 0, result.stdout + result.stderr
        assert "name: keep-me" in result.stdout
        assert "message: offline-value" in result.stdout
        assert "omit-me" not in result.stdout
        assert "not-selected" not in result.stdout

    @pytest.mark.verify
    def test_inspect_rejects_malformed_yaml(self, kapp):
        result = run(kapp, "tools", "inspect", "-f", "-", "--raw",
                     input="apiVersion: v1\nkind: ConfigMap\nmetadata: [\n")
        assert result.returncode != 0, result.stdout + result.stderr
        assert "yaml" in (result.stdout + result.stderr).lower()

    @pytest.mark.verify
    def test_diff_detects_changed_local_manifest(self, kapp, tmp_path):
        before = tmp_path / "before.yml"
        after = tmp_path / "after.yml"
        base = "apiVersion: v1\nkind: ConfigMap\nmetadata:\n  name: settings\ndata:\n  mode: "
        before.write_text(base + "old\n", encoding="utf-8")
        after.write_text(base + "new\n", encoding="utf-8")
        result = run(kapp, "tools", "diff", "-f", str(before), "--file2", str(after),
                     "--changes", "--color=false")
        assert result.returncode == 0, result.stdout + result.stderr
        assert "mode: old" in result.stdout
        assert "mode: new" in result.stdout
        assert "update" in result.stdout.lower()
