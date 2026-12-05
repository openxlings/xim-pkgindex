"""Portable cargo-machete payload and offline unused-dependency analysis."""
import json
import os
from pathlib import Path
import re
import subprocess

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

PKG = "cargo-machete"
PKG_FILE = "pkgs/c/cargo-machete.lua"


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
    executable = "cargo-machete.exe" if os.name == "nt" else "cargo-machete"
    root = Path(xlings_home()) / "subos"
    subos = os.environ.get("XLINGS_TEST_SUBOS")
    for name in ([subos] if subos else ["current", "default"]):
        binary = root / name / "bin" / executable
        if binary.is_file():
            return binary
    pytest.fail("cargo-machete shim is missing from the isolated xlings home")


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        result = subprocess.run(
            ["xlings", "install", under_test(PKG), "--yes", "--agent"],
            capture_output=True, text=True, timeout=180,
        )
        assert result.returncode == 0, result.stdout + result.stderr
        assert _shim().is_file()
        executable = "cargo-machete.exe" if os.name == "nt" else "cargo-machete"
        roots = list((Path(xlings_home()) / "data" / "xpkgs").glob("*-x-cargo-machete/*"))
        assert any(all((root / file).is_file() for file in
                       (executable, "LICENSE.md", "README.md")) for root in roots)


class TestVerify:
    @pytest.mark.verify
    def test_version(self, meta):
        result = subprocess.run([str(_shim()), "--version", "--json"],
                                capture_output=True, text=True, timeout=15)
        assert result.returncode == 0, result.stdout + result.stderr
        version = os.environ.get("XLINGS_TEST_VERSION") or re.search(
            r'\["latest"\]\s*=\s*\{\s*ref\s*=\s*"([^"]+)"', meta.raw_content
        ).group(1)
        assert json.loads(result.stdout) == {"version": version}

    @pytest.mark.verify
    def test_unused_dependency_offline(self, tmp_path):
        # Do not invoke cargo metadata: no Cargo toolchain, build or registry needed.
        manifest = tmp_path / "Cargo.toml"
        original = (
            '[package]\nname = "xim-machete-smoke"\nversion = "0.1.0"\n'
            'edition = "2021"\n[dependencies]\nunused_dependency = "1"\n'
        )
        manifest.write_text(original)
        (tmp_path / "src").mkdir()
        source = tmp_path / "src" / "main.rs"
        source.write_text("fn main() {}\n")
        environment = dict(os.environ, CARGO_NET_OFFLINE="true")
        command = [str(_shim()), "--json", str(tmp_path)]
        result = subprocess.run(command, cwd=tmp_path, env=environment,
                                capture_output=True, text=True, timeout=15)
        assert result.returncode == 1, result.stdout + result.stderr
        crate, = json.loads(result.stdout)["crates"]
        assert crate["package_name"] == "xim-machete-smoke"
        assert crate["unused"] == ["unused_dependency"]
        assert Path(crate["manifest_path"]).resolve() == manifest.resolve()
        assert manifest.read_text() == original
        assert not (tmp_path / "Cargo.lock").exists()
        assert not (tmp_path / "target").exists()

        # A dependency actually referenced by source must no longer be reported.
        source.write_text("use unused_dependency::Thing;\nfn main() {}\n")
        result = subprocess.run(command, cwd=tmp_path, env=environment,
                                capture_output=True, text=True, timeout=15)
        assert result.returncode == 0, result.stdout + result.stderr
        assert json.loads(result.stdout) == {}
