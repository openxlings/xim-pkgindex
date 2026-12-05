"""Packaging and offline client-only checks for KubeVirt's virtctl binary."""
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
    assert_required_fields,
    assert_uses_new_api,
    assert_valid_spec,
    assert_valid_type,
    assert_valid_xvm_node_kinds,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "virtctl"
PKG_FILE = "pkgs/v/virtctl.lua"
VERSION = "1.10.0"
REPO = Path(__file__).resolve().parents[2]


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
    def test_upstream_release_matrix_and_digests(self, meta):
        assert meta.programs == ["virtctl"]
        assert set(meta.platforms) == {"linux", "macosx", "windows"}
        assert re.search(r'archs\s*=\s*\{"x86_64",\s*"aarch64"\}', meta.raw_content)
        content = meta.raw_content
        expected = {
            "linux-amd64": "a46a344917e7131c5bdebcc186804b16127b9b6606525e39beacfbb9e326e737",
            "linux-arm64": "4295a93ec83fef3a236fdc2e2aa2bd45eebafc43070411f370678a21399984a5",
            "darwin-amd64": "d3922c0cee0e00a1c72321671316978feafa7db705fa808a6d555664fd0f0715",
            "darwin-arm64": "1b740833a3c688843e21cd6edf29c7a31bb67b15848bc55b35e3d70fbb12a2f7",
            "windows-amd64.exe": "6ca7456237aebb5f76ebab1e310f19064b0acafb1c6afde80f68463e8f0b9822",
        }
        assert all(digest in content for digest in expected.values())
        assert "virtctl-v${version}-linux-${arch_alias}" in content
        assert "virtctl-v${version}-darwin-${arch_alias}" in content
        assert "virtctl-v${version}-windows-amd64.exe" in content
        assert 'ref = "1.10.0"' in content
        assert "https://github.com/kubevirt/kubevirt/releases" in content

    @pytest.mark.static
    def test_no_typos(self):
        from tests.lib.assertions import assert_no_typos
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
    def test_imports_and_portable_lifecycle(self, meta):
        assert set(meta.imports) <= {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.xvm",
            "xim.pkgindex.shell",
        }
        assert not re.search(
            r"\b(?:path\.|is_host\(|try\s*\{|raise\(|os\.(?:host|arch|curdir|exists|execv|files)\()",
            meta.raw_content,
        )


class TestIndex:
    @pytest.mark.index
    def test_register(self):
        from tests.lib.assertions import assert_xim_add_succeeds
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test(PKG), timeout=300)


@pytest.fixture

def virtctl(tmp_path):
    suffix = ".exe" if os.name == "nt" else ""
    subos = Path(xlings_home()) / "subos"
    name = os.environ.get("XLINGS_TEST_SUBOS", "current")
    bindir = subos / name / "bin"
    if name == "current" and not bindir.is_dir():
        bindir = subos / "default" / "bin"
    shim = bindir / ("virtctl" + suffix)
    assert shim.is_file(), f"Missing virtctl shim: {shim}"
    env = {k: v for k, v in os.environ.items() if not k.startswith("KUBEVIRT_")}
    env.update(
        HOME=str(tmp_path), USERPROFILE=str(tmp_path),
        XDG_CONFIG_HOME=str(tmp_path),
        KUBECONFIG=str(tmp_path / "must-not-read-kubeconfig"),
    )

    def run(*args):
        return subprocess.run(
            [str(shim), *args], cwd=tmp_path, env=env,
            capture_output=True, text=True, encoding="utf-8", timeout=30,
        )

    return run


class TestVerify:
    @pytest.mark.verify
    def test_client_version_is_offline(self, virtctl):
        result = virtctl("version", "--client")
        assert result.returncode == 0, result.stdout + result.stderr
        assert f'GitVersion:"v{VERSION}"' in result.stdout, result.stdout
        assert "Server Version" not in result.stdout

    @pytest.mark.verify
    def test_client_only_flag_is_documented(self, virtctl):
        result = virtctl("version", "--help")
        assert result.returncode == 0, result.stderr
        assert "--client" in result.stdout, result.stdout
