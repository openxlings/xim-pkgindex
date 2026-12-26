"""测试 deepsuki-qqnt 包 (DeepSuki QQNT)"""
import pathlib
import re
import pytest
from tests.lib.xpkg_parser import parse_xpkg
from tests.lib.assertions import (
    assert_required_fields, assert_valid_spec, assert_valid_type,
    assert_no_typos, assert_no_exec_xvm, assert_no_bashrc_modification,
    assert_no_direct_path_modification, assert_uses_new_api,
    assert_xim_add_succeeds, assert_install_succeeds,
    assert_command_output, assert_xvm_registered,
)
from tests.lib.platform_utils import skip_if_not

PKG = "deepsuki-qqnt"
PKG_FILE = "pkgs/d/deepsuki-qqnt.lua"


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
    def test_registers_ok_bundle(self):
        body = pathlib.Path(PKG_FILE).read_text(encoding="utf-8")
        assert re.search(r'xvm\.add\("deepsuki-qqnt",\s*\{\s*file\s*=\s*OKB,\s*format\s*=\s*"ok"\s*\}\)', body)
        assert "qqnt_onebot-openkal.tar.gz" in body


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
        assert_install_succeeds(PKG, timeout=300)


class TestVerify:
    @pytest.mark.verify
    @skip_if_not('linux')
    def test_deepsuki_qqnt_help(self):
        assert_command_output("deepsuki-qqnt --help", contains="qqnt_onebot")

    @pytest.mark.verify
    @skip_if_not('linux')
    def test_xvm_deepsuki_qqnt(self):
        assert_xvm_registered("deepsuki-qqnt")
