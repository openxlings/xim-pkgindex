"""测试 libcxx-headers 包"""
import pytest
from tests.lib.xpkg_parser import parse_xpkg
from tests.lib.assertions import (
    assert_required_fields, assert_valid_spec, assert_valid_type,
    assert_no_typos, assert_no_exec_xvm, assert_no_bashrc_modification,
    assert_no_direct_path_modification, assert_uses_new_api,
    assert_xim_add_succeeds, assert_install_succeeds,
    assert_command_output,
)
from tests.lib.platform_utils import skip_if_not, under_test

PKG = "libcxx-headers"
PKG_FILE = "pkgs/l/libcxx-headers.lua"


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
    def test_std_remove_workaround_patch_and_revision(self, meta):
        """Revision 1 patches std/cstdio.inc for llvm/llvm-project#219639 and
        marks revision 0 unusable with floor, on every host (one archive)."""
        rc = meta.raw_content
        assert "using std::remove _LIBCPP_USING_IF_EXISTS;" in rc
        assert "fs.write(cstdio, patched)" in rc
        assert rc.count("revision = 1, floor = 1") == 3, \
            "linux, macosx and windows version entries must all carry revision 1 / floor 1"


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
        assert_install_succeeds(under_test(PKG, "22.1.8"))


class TestVerify:
    @pytest.mark.verify
    @skip_if_not('linux')
    def test_std_remove_using_if_exists_is_commented_out(self):
        assert_command_output(
            r'''
f="$(find "$XLINGS_HOME" -path '*/share/libc++/v1/std/cstdio.inc' | head -n 1)"
grep -F '// using std::remove _LIBCPP_USING_IF_EXISTS;' "$f"
''',
            contains="// using std::remove _LIBCPP_USING_IF_EXISTS;",
        )
