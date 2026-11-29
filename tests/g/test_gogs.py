"""Static metadata and isolation checks for the Gogs server package."""
import re

import pytest

from tests.lib.assertions import (
    assert_config_registers_package_name,
    assert_no_bashrc_modification,
    assert_no_direct_path_modification,
    assert_no_exec_xvm,
    assert_required_fields,
    assert_uses_new_api,
    assert_valid_spec,
    assert_valid_type,
)
from tests.lib.xpkg_parser import parse_xpkg

PKG_FILE = "pkgs/g/gogs.lua"


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


@pytest.mark.static
def test_required_metadata(meta):
    assert_required_fields(meta)
    assert_valid_spec(meta)
    assert_valid_type(meta)
    assert meta.name == "gogs"
    assert meta.spec == "2"
    assert meta.programs == ["gogs"]
    assert meta.has_install and meta.has_config and meta.has_uninstall
    assert meta.has_xvm_enable


@pytest.mark.static
def test_linux_v2_resources_have_verified_arch_hashes():
    source = open(PKG_FILE, encoding="utf-8").read()
    assert 'archs = {"x86_64", "aarch64"}' in source
    assert '["latest"] = { ref = "0.14.4" }' in source
    expected = {
        "x86_64": (
            "gogs_v0.14.4_linux_amd64.tar.gz",
            "9ee864cb64688daf3b73cb1ea4b8e871ecf55b0630a50e12918de5ac19b258d0",
        ),
        "aarch64": (
            "gogs_v0.14.4_linux_arm64.tar.gz",
            "4037dc2173ca3a3bfa69caf6390264822dc5a58fda8688911b937e90d08afbe8",
        ),
    }
    for arch, (asset, checksum) in expected.items():
        block = re.search(
            rf"{arch}\s*=\s*\{{(.*?)\n\s*\}},",
            source,
            re.DOTALL,
        )
        assert block, f"missing Linux {arch} resource entry"
        assert asset in block.group(1)
        assert checksum in block.group(1)
        assert re.search(rf"sha256\s*=\s*\"{checksum}\"", block.group(1))


@pytest.mark.static
def test_archive_layout_is_asserted():
    source = open(PKG_FILE, encoding="utf-8").read()
    assert 'payload.unpack{ extracted = "gogs" }' in source
    assert 'local required_files = {"gogs"}' in source
    assert "payload.require(required_files)" in source
    assert "payload.present(required_files)" in source


@pytest.mark.isolation
def test_xvm_registration_and_uninstall(meta):
    assert_config_registers_package_name(meta)
    source = meta.raw_content
    assert 'xvm.add("gogs", { bindir = pkginfo.install_dir() })' in source
    assert 'xvm.remove("gogs")' in source


@pytest.mark.isolation
def test_isolation_compliance():
    assert_no_exec_xvm(PKG_FILE)
    assert_no_bashrc_modification(PKG_FILE)
    assert_no_direct_path_modification(PKG_FILE)
    assert_uses_new_api(PKG_FILE)
