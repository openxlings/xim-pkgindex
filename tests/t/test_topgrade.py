"""topgrade: verified resources, isolated registration, and safe CLI checks."""
import re
import subprocess
from pathlib import Path

import pytest

from tests.lib.assertions import (
    assert_config_registers_package_name,
    assert_install_succeeds,
    assert_no_bashrc_modification,
    assert_no_direct_path_modification,
    assert_no_direct_pkg_manager,
    assert_no_exec_xvm,
    assert_no_typos,
    assert_required_fields,
    assert_uninstall_succeeds,
    assert_uses_new_api,
    assert_valid_spec,
    assert_valid_type,
    assert_valid_xvm_node_kinds,
    assert_xim_add_succeeds,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "topgrade"
PKG_FILE = "pkgs/t/topgrade.lua"
VERSION = "17.17.0"


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_metadata(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert meta.spec == "2"
        assert meta.name == PKG
        assert meta.programs == [PKG]
        assert set(meta.platforms) == {"linux", "macosx", "windows"}
        assert_no_typos(PKG_FILE)
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)

    @pytest.mark.static
    @pytest.mark.parametrize("platform,triple,hashes", [
        ("linux", "unknown-linux-musl.tar.gz", {
            "x86_64": "41c3e9e79ae7274461bad910401545250ffca1240805a55266270ef0af85c313",
            "aarch64": "10cccced7dd5bf1f27cbc7b8b333ea5f7bbbf818290b0a2452aa947f4dd01c08"}),
        ("macosx", "apple-darwin.tar.gz", {
            "x86_64": "16dca6ceb97021f26ea021faa98e00133d97f9cd42b30fa9e54a33d7021685a0",
            "aarch64": "8954d5ab7f559420be7cf4c6b4f10145abdb84e16d47d0379d42aa9c89de592b"}),
        ("windows", "pc-windows-msvc.zip", {
            "x86_64": "a411c6267f7bab1d012051594c2bc169a0ba797dcb6236caebdead3e520e030c"}),
    ])
    def test_verified_resource_matrix(self, meta, platform, triple, hashes):
        block = meta.raw_content.split(f"        {platform} = {{", 1)[1].split("\n        },", 1)[0]
        assert f"https://github.com/topgrade-rs/topgrade/releases/download/v${{version}}/topgrade-v${{version}}-${{arch}}-{triple}" in block
        assert f'["latest"] = {{ ref = "{VERSION}" }}' in block
        assert f'["{VERSION}"] = {{' in block
        entries = dict(re.findall(r'(x86_64|aarch64)\s*=\s*"([a-f0-9]{64})"', block))
        assert entries == hashes
        assert "xlings-res" not in meta.raw_content

    @pytest.mark.static
    def test_flat_payload_and_route(self, meta):
        assert 'payload.unpack{}' in meta.raw_content
        assert 'payload.require{exe}' in meta.raw_content
        assert 'xvm.add("topgrade", { bindir = pkginfo.install_dir() })' in meta.raw_content
        assert 'xvm.remove("topgrade")' in meta.raw_content


class TestIsolation:
    @pytest.mark.isolation
    def test_subos_boundary(self, meta):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        assert set(meta.imports) == {
            "xim.libxpkg.pkginfo", "xim.libxpkg.xvm", "xim.pkgindex.payload",
        }
        assert not re.search(r"\b(?:path\.|os\.host\(|is_host\(|raise\(|try\s*\{)", meta.raw_content)
        # Hooks must not run the upgrader: a normal invocation can modify host
        # software. Lifecycle verification only uses --version and --help.
        assert not re.search(r"\b(?:os|system)\.exec", meta.raw_content)


class TestIndex:
    @pytest.mark.index
    def test_registration(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test(PKG, VERSION))


class TestVerify:
    @pytest.mark.verify
    @pytest.mark.parametrize("argument,expected", [("--version", VERSION), ("--help", "Usage")])
    def test_cli(self, argument, expected):
        # Run the active SubOS shim directly without a login shell resetting
        # the test runner's PATH to the developer's unrelated home.
        result = subprocess.run(
            ["topgrade", argument], capture_output=True, text=True, timeout=15,
        )
        assert result.returncode == 0, result.stdout + result.stderr
        assert expected in result.stdout + result.stderr

    @pytest.mark.verify
    def test_uninstall(self):
        assert_uninstall_succeeds(under_test(PKG, VERSION))
        shims = Path(xlings_home()) / "subos"
        assert not list(shims.glob("*/bin/topgrade"))
        assert not list(shims.glob("*/bin/topgrade.exe"))
