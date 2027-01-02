"""Tests for the gale package."""
import pytest
from tests.lib.xpkg_parser import parse_xpkg
from tests.lib.assertions import (
    assert_required_fields, assert_valid_spec, assert_valid_type,
    assert_no_typos, assert_no_exec_xvm, assert_no_bashrc_modification,
    assert_no_direct_path_modification, assert_uses_new_api,
    assert_xim_add_succeeds, assert_install_succeeds,
    assert_command_output,
)
from tests.lib.platform_utils import skip_if_not

PKG = "gale"
PKG_FILE = "pkgs/g/gale.lua"


@pytest.fixture(scope="module")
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
    def test_v090_covers_published_assets(self, meta):
        expected = [
            "8db1befaaddc1f78e074535a18df701e29d9c233c38f1fef9924d7d437911f08",
            "b017f55f174e64ac71d59bb1af377f74fe53705117b0eb2fa42ee4d09178b323",
            "4557e64cf6810d2df03882b3d8acf63f5a8c018aa5c254a35de47604568d6d2f",
        ]
        for h in expected:
            assert h in meta.raw_content, f"missing measured sha256 {h}"

    @pytest.mark.static
    def test_v091_covers_published_assets(self, meta):
        expected = [
            "54746291d0619a8eb339c1cc66a83aa380d7a68e4be7cf926e5bc1a36b2b0f90",
            "0653100108d3784a6d30255f97448d345b8e5d72c41c683dfe312f5d38364b23",
            "6be4992bf439e6356f5514478597ca2aa04666630adedd8c1e39125589c118a2",
        ]
        for h in expected:
            assert h in meta.raw_content, f"missing measured sha256 {h}"

    @pytest.mark.static
    def test_v095_covers_published_assets(self, meta):
        expected = [
            "e758077f924d3d95f5afc46b9ea93049e99338a63b06b2071cf8a40fa3402af0",
            "836ac499798a322f4ce7a882577fb40ad2d1d001b7d5d4ef3cd9cebe6c7101ee",
            "3f69444751ee2042d3f451badfbaaae62127d7bf661b7aa7f5566f0a4ec9e4e8",
        ]
        for h in expected:
            assert h in meta.raw_content, f"missing measured sha256 {h}"

    @pytest.mark.static
    def test_v095_urls_and_latest(self, meta):
        expected = [
            "https://github.com/gale-labs/gale/releases/download/v0.9.5/gale-v0.9.5-linux-x86_64.tar.gz",
            "https://github.com/gale-labs/gale/releases/download/v0.9.5/gale-v0.9.5-macos-arm64.tar.gz",
            "https://github.com/gale-labs/gale/releases/download/v0.9.5/gale-v0.9.5-windows-x86_64.zip",
        ]
        for url in expected:
            assert url in meta.raw_content, f"missing release url {url}"

    @pytest.mark.static
    def test_v0_9_6_assets(self, meta):
        for url, digest in [
            ("https://github.com/gale-labs/gale/releases/download/v0.9.6/gale-v0.9.6-linux-x86_64.tar.gz",
             "b10f7ec5821fe877dda1c069f540fbdd3e08046d8f051a55092dbd0b5bc38295"),
            ("https://github.com/gale-labs/gale/releases/download/v0.9.6/gale-v0.9.6-macos-arm64.tar.gz",
             "7309d940633763d65f881a3ba99b3863d6976de5e51c728c6ba623724260173d"),
            ("https://github.com/gale-labs/gale/releases/download/v0.9.6/gale-v0.9.6-windows-x86_64.zip",
             "52cc832e38868ada22c8a979bf6d994535f9f00c84ac7105d1381d602546c896"),
        ]:
            assert url in meta.raw_content
            assert digest in meta.raw_content

    @pytest.mark.static
    def test_latest(self, meta):
        assert meta.raw_content.count('["latest"] = { ref = "0.9.6" }') == 3

    @pytest.mark.static
    def test_published_entries_kept(self, meta):
        for version in ("0.9.0", "0.9.1"):
            assert f'["{version}"] = {{' in meta.raw_content, f"missing version entry {version}"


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
    def test_gale(self):
        assert_command_output("gale --version", contains="0.9.6")

    @pytest.mark.verify
    @skip_if_not("linux")
    def test_gale_desktop_registered(self):
        assert_command_output("gale-desktop --help", contains="--serve")
