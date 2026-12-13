"""Tests for the pkgconf package."""
import pytest
from tests.lib.xpkg_parser import parse_xpkg
from tests.lib.assertions import (
    assert_required_fields, assert_valid_spec, assert_valid_type,
    assert_no_typos, assert_no_exec_xvm, assert_no_bashrc_modification,
    assert_no_direct_path_modification, assert_uses_new_api,
    assert_xim_add_succeeds, assert_install_succeeds,
    assert_uninstall_succeeds, assert_xvm_registered,
    assert_command_available, assert_valid_xvm_node_kinds,
)
from tests.lib.platform_utils import skip_if_not


PKG = "pkgconf"
PKG_FILE = "pkgs/p/pkgconf.lua"


@pytest.fixture(scope='module')
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_required_fields(self, meta):
        assert_required_fields(meta)

    @pytest.mark.static
    def test_valid_spec(self, meta):
        assert_valid_spec(meta)

    @pytest.mark.static
    def test_valid_type(self, meta):
        assert_valid_type(meta)

    @pytest.mark.static
    def test_no_typos(self):
        assert_no_typos(PKG_FILE)

    @pytest.mark.static
    def test_valid_xvm_node_kinds(self, meta):
        assert_valid_xvm_node_kinds(meta)

    @pytest.mark.static
    def test_both_architectures_have_both_regions(self):
        # The resource factory builds this package for both architectures and
        # publishes each to both regions; the entry must name all four copies.
        text = open(PKG_FILE, encoding="utf-8").read()
        for arch in ("x86_64", "aarch64"):
            asset = "pkgconf-3.0.11-linux-" + arch + ".tar.gz"
            assert "https://github.com/xlings-res/pkgconf/releases/download/3.0.11/" + asset in text
            assert "https://gitcode.com/xlings-res-1/pkgconf/releases/download/3.0.11/" + asset in text


class TestIndex:
    @pytest.mark.index
    def test_xim_add(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestIsolation:
    @pytest.mark.isolation
    def test_no_exec_xvm(self):
        assert_no_exec_xvm(PKG_FILE)

    @pytest.mark.isolation
    def test_no_bashrc(self):
        assert_no_bashrc_modification(PKG_FILE)

    @pytest.mark.isolation
    def test_no_path_modification(self):
        assert_no_direct_path_modification(PKG_FILE)

    @pytest.mark.isolation
    def test_new_api(self):
        assert_uses_new_api(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    @skip_if_not('linux')
    def test_install(self):
        assert_install_succeeds(PKG)


class TestVerify:
    @pytest.mark.verify
    @skip_if_not('linux')
    def test_xvm_registered(self):
        assert_xvm_registered(PKG)

    # A build tool is only as good as what a build reaches: the program on the
    # subos, run through its shim.
    @pytest.mark.verify
    @skip_if_not('linux')
    def test_the_program_runs(self):
        assert_command_available("pkgconf")


# Verify asserts the payload while it is installed, so uninstall -- which the
# install job already proves, shim leak included -- runs last in the module.
class TestUninstall:
    @pytest.mark.lifecycle
    @skip_if_not('linux')
    def test_uninstall(self):
        assert_uninstall_succeeds(PKG)
