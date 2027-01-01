"""esptool"""
import pytest
from tests.lib.xpkg_parser import parse_xpkg
from tests.lib.assertions import (
    assert_required_fields, assert_valid_spec, assert_valid_type,
    assert_no_typos, assert_no_exec_xvm, assert_no_bashrc_modification,
    assert_no_direct_path_modification, assert_uses_new_api,
    assert_xim_add_succeeds, assert_install_succeeds,
    assert_command_output, assert_xvm_shim_exists,
)
from tests.lib.platform_utils import project_root, skip_if_not

PKG = "esptool"
PKG_FILE = "pkgs/e/esptool.lua"


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


@pytest.fixture(scope="module")
def source_text():
    with open(f"{project_root()}/{PKG_FILE}", encoding="utf-8") as handle:
        return handle.read()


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
    def test_espefuse_is_not_registered(self, meta, source_text):
        # espefuse burns eFuses, which nothing undoes.
        assert meta.programs == ["esptool", "esp_rfc2217_server", "espsecure"]
        assert 'xvm.add("espefuse"' not in source_text

    @pytest.mark.static
    def test_declares_what_the_programs_load(self, source_text):
        assert 'deps = { "xim:glibc", "xim:zlib" }' in source_text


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
    @skip_if_not("linux")
    def test_install(self):
        assert_install_succeeds(PKG, timeout=900)


class TestVerify:
    @pytest.mark.verify
    @skip_if_not("linux")
    def test_version(self):
        assert_command_output("esptool version", contains="esptool v5")

    @pytest.mark.verify
    @skip_if_not("linux")
    def test_server_starts(self):
        # The programs unpack their Python when they start; `--help` shows that
        # it did. No port is opened.
        assert_command_output("esp_rfc2217_server --help", contains="RFC 2217")

    @pytest.mark.verify
    @skip_if_not("linux")
    def test_shims(self):
        for program in ("esptool", "esp_rfc2217_server", "espsecure"):
            assert_xvm_shim_exists(program)
