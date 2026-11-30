"""Static, isolation, and index coverage for upstream Television binaries."""
import re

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
from tests.lib.xpkg_parser import parse_xpkg

PKG = "television"
PKG_FILE = "pkgs/t/television.lua"
VERSION = "0.15.9"
UPSTREAM = "https://github.com/alexpasmantier/television"
SHA256 = {
    "x86_64": "87d47d071f3c3bac939b1e9b2c63e45c299c9ad31cf8711f63dede614d0c6608",
    "aarch64": "78a246170c9d83bea0f0c4a3fa8c9bc5cee80bbe66d34946d06fdc5a17a2cd1a",
}


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_metadata(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_no_typos(PKG_FILE)
        assert meta.name == PKG
        assert meta.spec == "2"
        assert meta.pkg_type == "package"
        assert meta.programs == ["tv"]
        assert meta.has_xvm_enable
        assert set(meta.platforms) == {"linux"}
        arches = re.search(r"\barchs\s*=\s*\{([^}]+)\}", meta.raw_content)
        assert arches
        assert set(re.findall(r'"([^\"]+)"', arches.group(1))) == set(SHA256)
        for field in ("homepage", "repo", "docs", "licenses", "status", "categories", "keywords"):
            assert re.search(rf"\b{field}\s*=", meta.raw_content), field

    @pytest.mark.static
    def test_v2_resources_are_pinned_per_arch(self, meta):
        xpm = meta.raw_content.split("    xpm = {", 1)[1].split("\n}\n\nimport(", 1)[0]
        assert f'["latest"] = {{ ref = "{VERSION}" }}' in xpm
        assert set(re.findall(r'\["([^\"]+)"\]\s*=', xpm)) == {"latest", VERSION}
        assert 'source = "https://github.com/alexpasmantier/television/releases/download/${version}/tv-${version}-${arch}-unknown-linux-gnu.tar.gz"' in xpm
        assert 'deps = { runtime = { "xim:glibc@>=2.39", "xim:gcc-runtime" } }' in xpm
        hashes = re.search(r"sha256\s*=\s*\{([^}]+)\}", xpm)
        assert hashes
        actual = dict(re.findall(r'(\w+)\s*=\s*"([0-9a-f]{64})"', hashes.group(1)))
        assert actual == SHA256

    @pytest.mark.static
    @pytest.mark.parametrize("arch", SHA256)
    def test_autoupdate_matches_release_assets(self, meta, arch):
        extension = meta.raw_content.split("    extensions = {", 1)[1].split("    xpm = {", 1)[0]
        assert f'source = "{UPSTREAM}/releases"' in extension
        url = re.search(rf'{arch}\s*=\s*"([^\"]+)"', extension)
        assert url
        resolved = url.group(1).replace("${tag}", VERSION)
        assert resolved == (
            f"{UPSTREAM}/releases/download/{VERSION}/"
            f"tv-{VERSION}-{arch}-unknown-linux-gnu.tar.gz"
        )

    @pytest.mark.static
    def test_archive_layout_and_payload_assertions(self, meta):
        install = meta.raw_content.split("function install()", 1)[1].split("\nend", 1)[0]
        assert 'pkginfo.install_file():match("([^/]+)%.tar%.gz$")' in install
        assert "payload.unpack({ extracted = extracted })" in install
        assert 'return payload.require({ "tv", "LICENSE" })' in install
        assert "Each GNU archive expands to a version/architecture directory containing tv." in meta.raw_content
        assert meta.has_install

    @pytest.mark.static
    def test_registration_and_removal(self, meta):
        assert meta.has_config and meta.has_uninstall
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)
        assert 'xvm.add("television", { type = "group" })' in meta.raw_content
        assert 'xvm.add("tv", {' in meta.raw_content
        assert 'xvm.remove("tv")' in meta.raw_content
        assert 'xvm.remove("television")' in meta.raw_content


@pytest.mark.isolation
def test_isolation_compliance():
    assert_no_exec_xvm(PKG_FILE)
    assert_no_bashrc_modification(PKG_FILE)
    assert_no_direct_path_modification(PKG_FILE)
    assert_no_direct_pkg_manager(PKG_FILE)
    assert_uses_new_api(PKG_FILE)


@pytest.mark.isolation
def test_runtime_api_boundary(meta):
    assert set(meta.imports) == {
        "xim.libxpkg.pkginfo", "xim.libxpkg.xvm", "xim.pkgindex.payload",
    }


@pytest.mark.index
def test_xim_add():
    assert_xim_add_succeeds(PKG_FILE)
