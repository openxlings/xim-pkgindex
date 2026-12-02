"""Quarto's official Linux release is self-contained and routes through xvm."""
from pathlib import Path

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
)
from tests.lib.xpkg_parser import parse_xpkg

PKG_FILE = "pkgs/q/quarto.lua"
VERSION = "1.11.9"
SHA256 = "9d037baa3b38ffac7217edca1d2e53760b0fab4d5749220740a32056e03a1530"


class TestStatic:
    @pytest.mark.static
    def test_metadata_and_release_resource(self):
        meta = parse_xpkg(PKG_FILE)
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_config_registers_package_name(meta)
        assert_no_typos(PKG_FILE)

        assert meta.name == "quarto"
        assert meta.programs == ["quarto"]
        assert set(meta.platforms) == {"linux"}
        assert 'archs = {"x86_64"}' in meta.raw_content
        assert f'["latest"] = {{ ref = "{VERSION}" }}' in meta.raw_content
        assert f'x86_64 = "{SHA256}"' in meta.raw_content
        assert f'quarto-${{version}}-linux-amd64.tar.gz' in meta.raw_content

    @pytest.mark.static
    def test_package_binds_bundled_command_and_checks_payload(self):
        source = Path(PKG_FILE).read_text(encoding="utf-8")
        for entry in (
            '"bin/quarto"',
            '"bin/tools/x86_64/deno"',
            '"bin/tools/x86_64/pandoc"',
            'payload.require(required_files())',
            'xvm.add("quarto", { bindir = pkginfo.install_dir() .. "/bin" })',
        ):
            assert entry in source
        assert "autoupdate" not in source


class TestIsolation:
    @pytest.mark.isolation
    def test_uses_subos_without_mutating_host_environment(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
