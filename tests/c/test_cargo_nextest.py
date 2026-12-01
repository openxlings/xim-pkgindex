"""Tests for the cargo-nextest package."""

import pytest
from tests.lib.xpkg_parser import parse_xpkg
from tests.lib.assertions import (
    assert_required_fields, assert_valid_spec, assert_valid_type,
    assert_no_typos, assert_no_exec_xvm, assert_no_bashrc_modification,
    assert_no_direct_path_modification, assert_uses_new_api,
    assert_no_direct_pkg_manager, assert_valid_xvm_node_kinds,
    assert_xim_add_succeeds, assert_install_succeeds,
    assert_command_output, assert_xvm_registered,
)
from tests.lib.platform_utils import skip_if_not

PKG = "cargo-nextest"
PKG_FILE = "pkgs/c/cargo-nextest.lua"


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_required_fields_and_spec(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)

    @pytest.mark.static
    def test_no_typos(self):
        assert_no_typos(PKG_FILE)

    @pytest.mark.static
    def test_release_hashes_and_autoupdate_tag(self, meta):
        expected_hashes = [
            "521c5f790ed07ee69d0a88403d9d86a8c8ab27977f12fc73f22aa4e7e14a0f71",
            "f168dbfe9c9c3a4b247cf10d9c260f3dac90a1373f5c4b1bfd3b0b8ac8d77095",
            "2fadf57df4243e691f088ee3bff4f4ab9af16da0c95a1db84b5cb1685e098a76",
            "cc6bf4b6a7ac18e462cd6c9bae67e26921b888249c2988c6acabf3df387ed9d6",
        ]
        for digest in expected_hashes:
            assert digest in meta.raw_content, f"missing verified release SHA-256 {digest}"
        assert meta.raw_content.count(expected_hashes[2]) == 2  # universal macOS asset
        assert 'tag = "cargo-nextest-${version}"' in meta.raw_content

    @pytest.mark.static
    def test_only_supported_platform_arches_are_declared(self, meta):
        assert set(meta.platforms) == {"linux", "macosx", "windows"}
        assert meta.programs == ["cargo-nextest"]
        assert "aarch64 = \"https://github.com/nextest-rs/nextest/releases/download/${tag}/cargo-nextest-${version}-aarch64-pc-windows-msvc.zip\"" not in meta.raw_content
        assert "aarch64 = \"89a3a53f81da769d9e67bee6c537bee2be668d2dec4084f3cb0dcfb615b063e8\"" not in meta.raw_content
        assert 'deps = { runtime = { "xim:vcruntime" } }' in meta.raw_content
        assert 'xvm.add("cargo-nextest", { bindir = pkginfo.install_dir() })' in meta.raw_content
        assert 'xvm.remove("cargo-nextest")' in meta.raw_content

    @pytest.mark.static
    def test_cargo_is_not_replaced_and_runtime_is_provider_owned(self, meta):
        assert meta.programs == ["cargo-nextest"]
        assert 'xvm.add("cargo",' not in meta.raw_content
        assert 'local runtime_files = fs.files(crt .. "/bin") or {}' in meta.raw_content
        assert 'os.cp(runtime_file, dir)' in meta.raw_content
        assert 'payload.require(is_windows and {"cargo-nextest.exe"} or {"cargo-nextest"})' in meta.raw_content
        assert "VCRUNTIME140" not in meta.raw_content


class TestIndex:
    @pytest.mark.index
    def test_xim_add(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestIsolation:
    @pytest.mark.isolation
    def test_no_exec_xvm(self):
        assert_no_exec_xvm(PKG_FILE)

    @pytest.mark.isolation
    def test_no_bashrc_modification(self):
        assert_no_bashrc_modification(PKG_FILE)

    @pytest.mark.isolation
    def test_no_direct_path_modification(self):
        assert_no_direct_path_modification(PKG_FILE)

    @pytest.mark.isolation
    def test_new_libxpkg_api_and_no_host_package_manager(self):
        assert_uses_new_api(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)

    @pytest.mark.isolation
    def test_valid_xvm_registration_kind(self, meta):
        assert_valid_xvm_node_kinds(meta)


class TestLifecycle:
    @pytest.mark.lifecycle
    @skip_if_not("linux")
    def test_install(self):
        assert_install_succeeds(PKG, timeout=240)


class TestVerify:
    @pytest.mark.verify
    @skip_if_not("linux")
    def test_cargo_plugin_invocation(self):
        assert_command_output(
            "cargo-nextest nextest --version",
            contains="cargo-nextest 0.9.152",
        )
        assert_xvm_registered("cargo-nextest")
