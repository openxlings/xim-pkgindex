"""Package contracts and offline template generation for cargo-generate."""

import os
from pathlib import Path
import shutil
import subprocess

import pytest
from tests.lib.assertions import (
    assert_required_fields, assert_valid_spec, assert_valid_type,
    assert_no_typos, assert_no_exec_xvm, assert_no_bashrc_modification,
    assert_no_direct_path_modification, assert_uses_new_api,
    assert_no_direct_pkg_manager, assert_valid_xvm_node_kinds,
    assert_xim_add_succeeds, assert_install_succeeds, assert_xvm_registered,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "cargo-generate"
PKG_FILE = "pkgs/c/cargo-generate.lua"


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


class TestIsolation:
    @pytest.mark.isolation
    def test_subos_isolation(self, meta):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_valid_xvm_node_kinds(meta)


class TestIndex:
    @pytest.mark.index
    def test_registration(self):
        assert_xim_add_succeeds(PKG_FILE)


def _payload():
    namespace = under_test(PKG).split(":", 1)[0]
    store = Path(xlings_home()) / "data" / "xpkgs" / f"{namespace}-x-{PKG}"
    executable = PKG + (".exe" if os.name == "nt" else "")
    candidates = list(store.glob(f"*/{executable}"))
    assert len(candidates) == 1, f"Expected one installed payload in {store}: {candidates}"
    return candidates[0]


def _shim():
    executable = PKG + (".exe" if os.name == "nt" else "")
    subos = Path(xlings_home()) / "subos"
    for name in (os.environ.get("XLINGS_TEST_SUBOS", "current"), "default"):
        candidate = subos / name / "bin" / executable
        if candidate.is_file():
            return candidate
    pytest.fail(f"Missing cargo-generate shim in {subos}")


def _run(command, **kwargs):
    result = subprocess.run(
        [str(arg) for arg in command], capture_output=True, text=True,
        encoding="utf-8", timeout=30, **kwargs,
    )
    assert result.returncode == 0, result.stdout + result.stderr
    return result


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install_has_real_payload(self):
        assert_install_succeeds(under_test(PKG), timeout=240)
        payload = _payload()
        for filename in ("README.md", "LICENSE-MIT", "LICENSE-APACHE"):
            assert (payload.parent / filename).is_file()
        assert "cargo generate" in _run([payload, "--version"]).stdout


class TestVerify:
    @pytest.mark.verify
    def test_version_through_subos(self):
        assert "cargo generate" in _run([_shim(), "--version"]).stdout
        assert_xvm_registered(PKG)

    @pytest.mark.verify
    @pytest.mark.parametrize("name", ["tiny-project", "Mixed Case Project"])
    def test_offline_local_template(self, tmp_path, name):
        template = tmp_path / "template with spaces"
        template.mkdir()
        (template / "Cargo.toml").write_text(
            '[package]\nname = "{{project-name}}"\nversion = "0.1.0"\nedition = "2021"\n',
            encoding="utf-8",
        )
        (template / "src").mkdir()
        (template / "src" / "lib.rs").write_text(
            'pub fn {{crate_name}}() -> &\'static str { "{{project-name}}" }\n',
            encoding="utf-8",
        )
        _run([
            _shim(), "generate", "--path", template, "--name", name,
            "--destination", tmp_path, "--silent", "--vcs", "none",
            "--no-workspace", "--no-fmt", "--lib",
        ], cwd=tmp_path)
        expected = "tiny-project" if name == "tiny-project" else "mixed-case-project"
        generated = tmp_path / expected
        assert f'name = "{expected}"' in (generated / "Cargo.toml").read_text(encoding="utf-8")
        assert (generated / "src" / "lib.rs").read_text(encoding="utf-8") == (
            f'pub fn {expected.replace("-", "_")}() -> &\'static str {{ "{expected}" }}\n'
        )
        assert not (generated / ".git").exists()
        assert "{{project-name}}" in (template / "Cargo.toml").read_text(encoding="utf-8")

    @pytest.mark.verify
    def test_cargo_plugin_routing_when_cargo_available(self):
        cargo = shutil.which("cargo")
        if cargo is None:
            pytest.skip("Cargo is optional for standalone template generation")
        env = dict(os.environ)
        env["PATH"] = str(_shim().parent) + os.pathsep + env.get("PATH", "")
        assert "cargo generate" in _run([cargo, "generate", "--version"], env=env).stdout
