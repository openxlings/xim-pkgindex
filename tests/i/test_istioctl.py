"""Static, isolation, lifecycle and offline functional tests for istioctl."""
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
    assert_platform_supported,
    assert_required_fields,
    assert_uses_new_api,
    assert_valid_spec,
    assert_valid_type,
    assert_valid_xvm_node_kinds,
    assert_xim_add_succeeds,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "istioctl"
PKG_FILE = "pkgs/i/istioctl.lua"
VERSION = os.environ.get("XLINGS_TEST_VERSION", "1.32.0")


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
        assert meta.programs == [PKG]
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)
        assert_no_typos(PKG_FILE)

    @pytest.mark.static
    def test_platforms(self, meta):
        for platform in ("linux", "macosx", "windows"):
            assert_platform_supported(meta, platform)


class TestIsolation:
    @pytest.mark.isolation
    @pytest.mark.parametrize("check", [
        assert_no_exec_xvm,
        assert_no_bashrc_modification,
        assert_no_direct_path_modification,
        assert_uses_new_api,
        assert_no_direct_pkg_manager,
    ])
    def test_isolation(self, check):
        check(PKG_FILE)


class TestIndex:
    @pytest.mark.index
    def test_register(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test(PKG, VERSION))


class TestVerify:
    def _run(self, tmp_path, *args):
        suffix = ".exe" if os.name == "nt" else ""
        subos = Path(xlings_home()) / "subos"
        selected = os.environ.get("XLINGS_TEST_SUBOS", "current")
        bindir = subos / selected / "bin"
        if not bindir.is_dir():
            bindir = subos / "default" / "bin"
        shim = bindir / (PKG + suffix)
        assert shim.is_file(), f"Missing installed shim: {shim}"
        home = tmp_path / "home"
        home.mkdir(exist_ok=True)
        env = dict(os.environ, HOME=str(home), USERPROFILE=str(home),
                   XDG_CONFIG_HOME=str(home / ".config"),
                   KUBECONFIG=str(home / "missing-kubeconfig"))
        return subprocess.run([str(shim), *args], env=env, cwd=tmp_path,
                              capture_output=True, text=True, encoding="utf-8",
                              timeout=30)

    @pytest.mark.verify
    def test_client_version(self, tmp_path):
        result = self._run(tmp_path, "version", "--remote=false", "--short")
        assert result.returncode == 0, result.stdout + result.stderr
        assert VERSION in result.stdout

    @pytest.mark.verify
    def test_analyze_files_without_cluster(self, tmp_path):
        manifest = tmp_path / "namespace.yaml"
        manifest.write_text(
            "apiVersion: v1\nkind: Namespace\nmetadata:\n"
            "  name: offline-test\n  labels:\n    istio-injection: disabled\n",
            encoding="utf-8",
        )
        valid = self._run(tmp_path, "analyze", "--use-kube=false", "--output=json",
                          "--namespace=offline-test", str(manifest))
        assert valid.returncode == 0, valid.stdout + valid.stderr
        assert json.loads(valid.stdout) == []

        manifest.write_text(manifest.read_text(encoding="utf-8") +
            "---\napiVersion: networking.istio.io/v1\nkind: VirtualService\n"
            "metadata:\n  name: offline-route\n  namespace: offline-test\n"
            "spec:\n  hosts: [example.test]\n  gateways: [missing-gateway]\n"
            "  http:\n  - route:\n    - destination:\n        host: example.test\n",
            encoding="utf-8",
        )
        invalid = self._run(tmp_path, "analyze", "--use-kube=false", "--output=json",
                            "--namespace=offline-test", str(manifest))
        # Upstream intentionally uses failure exit codes only for log output;
        # JSON consumers must inspect each diagnostic's severity instead.
        assert invalid.returncode == 0, invalid.stdout + invalid.stderr
        diagnostics = json.loads(invalid.stdout)
        assert any(d["code"] == "IST0101" and d["level"] == "Error"
                   for d in diagnostics), diagnostics
        assert "missing-gateway" in invalid.stdout
