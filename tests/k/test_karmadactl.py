"""Static, isolated-lifecycle, and offline CLI tests for karmadactl."""
import os
from pathlib import Path
import re
import subprocess

import pytest

from tests.lib.assertions import (
    assert_config_registers_package_name,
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
)
from tests.lib.platform_utils import current_platform, under_test, xlings_home
from tests.lib.xlings_client import XlingsClient
from tests.lib.xpkg_parser import parse_xpkg
from tests.lib.xvm_client import XvmClient

PKG = "karmadactl"
PKG_FILE = "pkgs/k/karmadactl.lua"
VERSION = "1.19.2"
REPO = Path(__file__).resolve().parents[2]
EXPECTED_SHA256 = {
    "9b7a030b408177cdb78937c12bc06a3c7a28f83ab67c26664c4714a806161f4a",
    "8828f7581c7f335029bcb4a0959c9092c8f71c983510a1aedbcc88a5e6ff370f",
    "e843be5262bb4249afa0df02b519b638b8c7b010c652c16b27297519ae9caab8",
    "a0f4016ac1fe28da864de61e2c6d0844fd8b09eea5879234561bc31f21ae7caa",
}


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_metadata_and_platform_scope(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert meta.spec == "2"
        assert_valid_type(meta)
        assert_valid_xvm_node_kinds(meta)
        assert_config_registers_package_name(meta)
        assert meta.name == PKG
        assert meta.programs == [PKG]
        assert set(meta.platforms) == {"linux", "macosx"}
        assert_no_typos(PKG_FILE)

    @pytest.mark.static
    def test_official_version_and_complete_hash_matrix(self, meta):
        source = meta.raw_content
        assert re.search(r'archs\s*=\s*\{\s*"x86_64"\s*,\s*"aarch64"\s*\}', source)
        assert source.count('["latest"] = { ref = "1.19.2" }') == 2
        assert source.count('arch_alias = { x86_64 = "amd64", aarch64 = "arm64" }') == 2
        assert set(re.findall(r'(?<![0-9a-f])[0-9a-f]{64}(?![0-9a-f])', source)) == EXPECTED_SHA256
        for asset in (
            "karmadactl-linux-amd64.tgz",
            "karmadactl-linux-arm64.tgz",
            "karmadactl-darwin-amd64.tgz",
            "karmadactl-darwin-arm64.tgz",
        ):
            assert asset in source
        assert 'licenses = {"Apache-2.0"}' in source
        assert 'xvm.add("karmadactl", { bindir = pkginfo.install_dir() })' in source


class TestIsolation:
    @pytest.mark.isolation
    def test_subos_compliance(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        source = (REPO / PKG_FILE).read_text(encoding="utf-8")
        assert not re.search(r"\b(?:path\.|is_host\(|os\.host\(|raise\()", source)
        assert set(re.findall(r'import\("([^"]+)"\)', source)) <= {
            "xim.libxpkg.fs",
            "xim.libxpkg.pkginfo",
            "xim.libxpkg.system",
            "xim.libxpkg.xvm",
            "xim.pkgindex.payload",
        }


class TestIndex:
    @pytest.mark.index
    def test_xim_add(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycleAndOfflineVerify:
    @pytest.mark.lifecycle
    @pytest.mark.verify
    @pytest.mark.skipif(
        current_platform() not in {"linux", "macosx"},
        reason="karmadactl ships Linux and Darwin binaries only",
    )
    def test_install_shim_offline_help_version_and_uninstall(self, tmp_path):
        installed, output = XlingsClient.install(under_test(PKG, VERSION))
        assert installed, output
        assert XvmClient.is_registered(PKG)

        subos_root = Path(xlings_home()) / "subos"
        subos_names = [os.environ.get("XLINGS_TEST_SUBOS"), "current", "default"]
        shim = next(
            (subos_root / name / "bin" / PKG for name in dict.fromkeys(subos_names)
             if name and (subos_root / name / "bin" / PKG).is_file()),
            None,
        )
        assert shim is not None, f"missing karmadactl shim under {subos_root}"

        kubeconfig = tmp_path / "must-not-be-created.kubeconfig"
        env = os.environ.copy()
        env["KUBECONFIG"] = str(kubeconfig)
        for args, expected in (
            (["--help"], "Kubernetes Cluster Federation"),
            (["version"], 'GitVersion:"v1.19.2"'),
        ):
            result = subprocess.run(
                [str(shim), *args], capture_output=True, text=True,
                encoding="utf-8", errors="replace", timeout=20, env=env,
            )
            output = result.stdout + result.stderr
            assert result.returncode == 0, output
            assert expected in output, output
            assert not kubeconfig.exists(), "offline CLI probe created a kubeconfig"

        removed, output = XlingsClient.remove(under_test(PKG))
        assert removed, output
        assert not shim.exists(), f"xvm shim remained after uninstall: {shim}"
        assert not XvmClient.is_registered(PKG), "karmadactl registration remained after uninstall"
