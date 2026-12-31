"""Tests for miyu-agent:miyu (Miyu terminal edition)."""
import pathlib
import pytest
from tests.lib.xpkg_parser import parse_xpkg
from tests.lib.assertions import (
    assert_required_fields, assert_valid_spec, assert_valid_type,
    assert_no_typos, assert_valid_xvm_node_kinds,
    assert_no_exec_xvm, assert_no_bashrc_modification,
    assert_no_direct_path_modification, assert_uses_new_api,
    assert_no_direct_pkg_manager,
    assert_xim_add_succeeds, assert_install_succeeds,
    assert_command_output, assert_xvm_registered,
)
from tests.lib.platform_utils import skip_if_not

NAMESPACE = "miyu-agent"
PKG = f"{NAMESPACE}:miyu"
PKG_FILE = "pkgs/m/miyu.lua"
VERSION = "2026.12.10"


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_required_fields(self, meta):
        assert_required_fields(meta)
        assert meta.namespace == NAMESPACE

    @pytest.mark.static
    def test_valid_spec(self, meta):
        assert_valid_spec(meta)
        assert meta.spec == "2"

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
    def test_payload_checks_and_no_script_marker(self):
        body = pathlib.Path(PKG_FILE).read_text(encoding="utf-8")
        assert "miyu-extract" in body
        assert "miyu-sandbox" in body
        assert "miyu-watchdog" in body
        assert "miyu-tui" in body
        assert "resources" in body
        code = "\n".join(
            line for line in body.splitlines() if not line.lstrip().startswith("--")
        )
        assert 'channel = "script"' not in code
        assert "install.toml" not in code
        assert "xim:glibc@>=2.39" in body
        assert "xim:gcc-runtime@>=15.1.0" in body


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
    def test_no_direct_pkg_manager(self):
        assert_no_direct_pkg_manager(PKG_FILE)

    @pytest.mark.isolation
    def test_new_api(self):
        assert_uses_new_api(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    @skip_if_not("linux")
    def test_install(self):
        assert_install_succeeds(PKG, timeout=300)


class TestVerify:
    @pytest.mark.verify
    @skip_if_not("linux")
    def test_miyu_version(self):
        assert_command_output("miyu --version", contains=f"miyu {VERSION}")

    @pytest.mark.verify
    @skip_if_not("linux")
    def test_xvm_miyu(self):
        assert_xvm_registered("miyu")
