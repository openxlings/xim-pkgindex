"""Tests for the isolated K3s standalone binary package."""
import re

import pytest
from tests.lib.xpkg_parser import parse_xpkg
from tests.lib.assertions import (
    assert_required_fields,
    assert_valid_spec,
    assert_valid_type,
    assert_no_typos,
    assert_no_exec_xvm,
    assert_no_bashrc_modification,
    assert_no_direct_path_modification,
    assert_uses_new_api,
    assert_config_registers_package_name,
    assert_xim_add_succeeds,
    assert_install_succeeds,
    assert_command_output,
    assert_xvm_registered,
)
from tests.lib.platform_utils import skip_if_not

PKG = "k3s"
PKG_FILE = "pkgs/k/k3s.lua"
VERSION = "1.37.2+k3s1"
AMD64_SHA256 = "265b3ee6a3198ef14033c63ef46cbb32370d83795199fb6d1b01f21575eddbda"
ARM64_SHA256 = "a779ccf1e5e2e33a62f5a29c2f1c0bbf99431e100579d4c10f0aa0742a6aa84b"


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


@pytest.fixture(scope="module")
def code(meta):
    return meta.raw_content


class TestStatic:
    @pytest.mark.static
    def test_required_fields(self, meta):
        assert_required_fields(meta)
        assert meta.name == PKG
        assert 'archs = {"x86_64", "aarch64"}' in meta.raw_content
        assert 'status = "stable"' in meta.raw_content
        assert 'categories = {"devops", "kubernetes", "containers", "tools"}' in meta.raw_content
        assert 'programs = {"k3s"}' in meta.raw_content
        assert "xvm_enable = true" in meta.raw_content

    @pytest.mark.static
    def test_v2_metadata_and_registration(self, meta):
        assert_valid_spec(meta)
        assert meta.spec == "2"
        assert_valid_type(meta)
        assert_config_registers_package_name(meta)

    @pytest.mark.static
    def test_no_typos(self):
        assert_no_typos(PKG_FILE)

    @pytest.mark.static
    def test_linux_architecture_assets_and_hashes(self, code):
        assert f'["latest"] = {{ ref = "{VERSION}" }}' in code
        assert f'["{VERSION}"] = {{' in code
        assert 'source = "https://github.com/k3s-io/k3s/releases/download/v${version}/${arch_alias}"' in code
        assert 'arch_alias = { x86_64 = "k3s", aarch64 = "k3s-arm64" }' in code
        hashes = dict(re.findall(r'^\s*(x86_64|aarch64)\s*=\s*"([0-9a-f]{64})"', code, re.MULTILINE))
        assert hashes == {"x86_64": AMD64_SHA256, "aarch64": ARM64_SHA256}

    @pytest.mark.static
    def test_autoupdate_targets_the_same_assets(self, code):
        assert 'source = "https://github.com/k3s-io/k3s/releases"' in code
        assert 'x86_64 = "https://github.com/k3s-io/k3s/releases/download/${tag}/k3s"' in code
        assert 'aarch64 = "https://github.com/k3s-io/k3s/releases/download/${tag}/k3s-arm64"' in code

    @pytest.mark.static
    def test_installs_only_binary_without_service_or_host_config(self, code):
        assert "pkginfo.install_file()" in code
        assert "pkginfo.install_dir()" in code
        assert 'os.mv(pkginfo.install_file(), target)' in code
        assert re.search(r'fs\.chmod\([^)]*"\+x"\)', code)
        assert 'assert(os.isfile(target), "k3s: missing installed executable")' in code
        assert 'xvm.add("k3s", { bindir = bindir })' in code
        assert 'xvm.remove("k3s")' in code
        lowered = code.lower()
        for forbidden in ("systemctl", "/etc/rancher", "get.k3s.io", "install.sh"):
            assert forbidden not in lowered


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
        assert_install_succeeds(PKG)


class TestVerify:
    @pytest.mark.verify
    @skip_if_not("linux")
    def test_version_command_does_not_start_server(self):
        assert_command_output("k3s --version", contains="k3s version")

    @pytest.mark.verify
    @skip_if_not("linux")
    def test_xvm_k3s(self):
        assert_xvm_registered("k3s")
