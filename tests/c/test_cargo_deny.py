"""Cargo deny portable payload, isolation and offline configuration generation."""
import os
from pathlib import Path
import re
import subprocess
import tomllib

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
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "cargo-deny"
PKG_FILE = "pkgs/c/cargo-deny.lua"


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_metadata(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert meta.spec == "2"
        assert_valid_type(meta)
        assert_no_typos(PKG_FILE)
        assert_valid_xvm_node_kinds(meta)
        assert_config_registers_package_name(meta)


class TestIsolation:
    @pytest.mark.isolation
    def test_subos_policy(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)

    @pytest.mark.isolation
    def test_public_lua_api(self):
        source = Path(PKG_FILE).read_text()
        assert set(re.findall(r'import\("([^\"]+)"\)', source)) <= {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.xvm",
            "xim.pkgindex.payload",
        }
        assert not re.search(r"\b(?:path\.|is_host\(|os\.host\(|raise\()", source)


class TestIndex:
    @pytest.mark.index
    def test_register(self):
        assert_xim_add_succeeds(PKG_FILE)


def _shim():
    executable = "cargo-deny.exe" if os.name == "nt" else "cargo-deny"
    root = Path(xlings_home()) / "subos"
    subos = os.environ.get("XLINGS_TEST_SUBOS")
    for name in ([subos] if subos else ["current", "default"]):
        binary = root / name / "bin" / executable
        if binary.is_file():
            return binary
    pytest.fail("cargo-deny shim is missing from the isolated xlings home")


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        result = subprocess.run(
            ["xlings", "install", under_test(PKG), "--yes", "--agent"],
            capture_output=True, text=True, timeout=180,
        )
        assert result.returncode == 0, result.stdout + result.stderr
        assert _shim().is_file()
        executable = "cargo-deny.exe" if os.name == "nt" else "cargo-deny"
        roots = list((Path(xlings_home()) / "data" / "xpkgs").glob("*-x-cargo-deny/*"))
        assert any(all((root / file).is_file() for file in
                       (executable, "LICENSE-MIT", "LICENSE-APACHE", "README.md"))
                   for root in roots)


class TestVerify:
    @pytest.mark.verify
    def test_cargo_plugin_version(self, meta):
        # Cargo invokes external subcommands as `cargo-deny deny ...`.
        result = subprocess.run([str(_shim()), "deny", "--version"],
                                capture_output=True, text=True, timeout=15)
        assert result.returncode == 0, result.stdout + result.stderr
        version = os.environ.get("XLINGS_TEST_VERSION") or re.search(
            r'\["latest"\]\s*=\s*\{\s*ref\s*=\s*"([^"]+)"', meta.raw_content
        ).group(1)
        assert result.stdout.strip() == "cargo-deny " + version

    @pytest.mark.verify
    def test_offline_init(self, tmp_path):
        # No Cargo toolchain, registry access, advisory fetch or user config.
        (tmp_path / "Cargo.toml").write_text(
            '[package]\nname = "xim-deny-smoke"\nversion = "0.1.0"\n'
            'edition = "2021"\nlicense = "MIT"\n'
        )
        (tmp_path / "src").mkdir()
        (tmp_path / "src" / "main.rs").write_text("fn main() {}\n")
        result = subprocess.run(
            [str(_shim()), "deny", "--offline", "init"], cwd=tmp_path,
            capture_output=True, text=True, timeout=15,
        )
        assert result.returncode == 0, result.stdout + result.stderr
        config = tomllib.loads((tmp_path / "deny.toml").read_text())
        assert {"advisories", "licenses", "bans", "sources"} <= config.keys()
