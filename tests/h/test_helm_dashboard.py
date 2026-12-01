"""helm-dashboard standalone binary package contract and smoke tests."""
import os
from pathlib import Path
import re
import subprocess

import pytest

from tests.lib.assertions import (
    assert_no_bashrc_modification,
    assert_no_direct_path_modification,
    assert_no_direct_pkg_manager,
    assert_no_exec_xvm,
    assert_required_fields,
    assert_uses_new_api,
    assert_valid_spec,
    assert_valid_type,
    assert_xim_add_succeeds,
    assert_xvm_registered,
    assert_install_succeeds,
)
from tests.lib.platform_utils import skip_if_not, under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "helm-dashboard"
PKG_FILE = "pkgs/h/helm-dashboard.lua"
CHECKSUMS = {
    "linux/x86_64": "f501875282d419a3bb09415b6d059d1c86b89936ad1feb8c30dfd27f6c82e05d",
    "linux/aarch64": "2421bdf8754db3033a825ca268c30c1b9276a12b3648b2668da5b0a23dc4cf66",
    "macosx/x86_64": "0a90b527caa457b24740822c9acae793cecfe30a610c7499315caa7e0b46e816",
    "macosx/aarch64": "e21f51d41d8be111754eea9d0f719b81a46a43100994c737805d2c7baa0ecb3c",
    "windows/x86_64": "6d736671fe679c44b41c92c2be7a95329234e269755153541ab6f1ee4c66fa9a",
}


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_metadata_and_complete_resource_matrix(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert set(meta.platforms) == {"linux", "macosx", "windows"}
        source = Path(PKG_FILE).read_text(encoding="utf-8")
        for key, digest in CHECKSUMS.items():
            assert digest in source, key
            assert re.fullmatch(r"[0-9a-f]{64}", digest)
        assert "helm-dashboard" in source



class TestIsolation:
    @pytest.mark.isolation
    def test_hooks_follow_subos_contract(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        source = Path(PKG_FILE).read_text(encoding="utf-8")
        assert set(re.findall(r'import\("([^"]+)"\)', source)) <= {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.system",
            "xim.libxpkg.xvm", "xim.pkgindex.winpath",
        }
        assert not re.search(r"\b(?:path\.|is_host\(|os\.host\(|raise\()", source)
        assert 'xvm.add("helm-dashboard"' in source


class TestIndex:
    @pytest.mark.index
    def test_xim_add(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    @skip_if_not("linux")
    def test_install(self):
        assert_install_succeeds(under_test(PKG))


class TestVerify:
    def _shim(self):
        bindir = Path(xlings_home()) / "subos" / os.environ.get("XLINGS_TEST_SUBOS", "current") / "bin"
        if not bindir.is_dir():
            bindir = bindir.parent.parent / os.environ.get("XLINGS_TEST_SUBOS", "default") / "bin"
        shim = bindir / "helm-dashboard"
        assert shim.is_file(), f"Missing xvm shim: {shim}"
        return shim

    @pytest.mark.verify
    @skip_if_not("linux")
    def test_registered_help_and_version_are_offline(self):
        assert_xvm_registered(PKG)
        shim = self._shim()
        help_result = subprocess.run([str(shim), "--help"], capture_output=True,
                                      text=True, timeout=30)
        assert help_result.returncode == 0, help_result.stdout + help_result.stderr
        assert "--no-browser" in help_result.stdout

        version_result = subprocess.run([str(shim), "--version"], capture_output=True,
                                         text=True, timeout=30)
        assert version_result.returncode == 0, version_result.stdout + version_result.stderr
        assert version_result.stdout.strip() == "2.1.4"
