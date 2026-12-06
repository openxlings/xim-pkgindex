"""OpenBao CLI packaging and offline policy formatting tests."""
import os
from pathlib import Path
import re
import subprocess

import pytest

from tests.lib.xpkg_parser import parse_xpkg
from tests.lib.assertions import (
    assert_config_registers_package_name,
    assert_install_succeeds,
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

PKG = "openbao"
PKG_FILE = "pkgs/o/openbao.lua"


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    @pytest.mark.parametrize("check", [
        assert_required_fields,
        assert_valid_spec,
        assert_valid_type,
        assert_config_registers_package_name,
        assert_valid_xvm_node_kinds,
    ])
    def test_metadata(self, meta, check):
        check(meta)

    @pytest.mark.static
    def test_no_typos(self):
        assert_no_typos(PKG_FILE)


class TestIsolation:
    @pytest.mark.isolation
    @pytest.mark.parametrize("check", [
        assert_no_bashrc_modification,
        assert_no_direct_path_modification,
        assert_no_direct_pkg_manager,
        assert_no_exec_xvm,
        assert_uses_new_api,
    ])
    def test_subos_compliance(self, check):
        check(PKG_FILE)

    @pytest.mark.isolation
    def test_portable_hooks(self, meta):
        assert set(meta.imports) <= {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.system",
            "xim.libxpkg.xvm", "xim.pkgindex.payload",
        }
        assert not re.search(
            r"\b(?:path\.|is_host\(|try\s*\{|raise\(|os\.(?:host|arch|curdir|exists|execv|files)\()",
            meta.raw_content,
        )


class TestIndex:
    @pytest.mark.index
    def test_register(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test(PKG), timeout=300)


@pytest.fixture
def bao(tmp_path):
    suffix = ".exe" if os.name == "nt" else ""
    subos = Path(xlings_home()) / "subos"
    name = os.environ.get("XLINGS_TEST_SUBOS", "current")
    bindir = subos / name / "bin"
    if name == "current" and not bindir.is_dir():
        bindir = subos / "default" / "bin"
    shim = bindir / ("bao" + suffix)
    assert shim.is_file(), f"Missing bao shim: {shim}"
    assert not (bindir / ("openbao" + suffix)).exists(), "Group must not create an orphan shim"
    env = {k: v for k, v in os.environ.items() if not k.startswith(("BAO_", "VAULT_"))}
    env.update(HOME=str(tmp_path), USERPROFILE=str(tmp_path), XDG_CONFIG_HOME=str(tmp_path))

    def run(*args):
        return subprocess.run(
            [str(shim), *args], cwd=tmp_path, env=env,
            capture_output=True, text=True, encoding="utf-8", timeout=30,
        )

    return run


class TestVerify:
    @pytest.mark.verify
    def test_version_and_help(self, bao):
        version = bao("version")
        assert version.returncode == 0, version.stderr
        expected = os.environ.get("XLINGS_TEST_VERSION", "2.7.3")
        assert f"OpenBao v{expected}" in version.stdout, version.stdout
        help_result = bao("-help")
        assert help_result.returncode == 0, help_result.stderr
        assert "policy" in help_result.stdout, help_result.stdout

    @pytest.mark.verify
    def test_policy_format_offline(self, bao, tmp_path):
        policy = tmp_path / "read-policy.hcl"
        policy.write_text('path "secret/data/demo" {capabilities=["read","list"]}\n', encoding="utf-8")
        result = bao("policy", "fmt", str(policy))
        assert result.returncode == 0, result.stdout + result.stderr
        formatted = policy.read_text(encoding="utf-8")
        assert 'capabilities = ["read", "list"]' in formatted, formatted
        assert 'path "secret/data/demo" {' in formatted, formatted
        again = bao("policy", "fmt", str(policy))
        assert again.returncode == 0, again.stdout + again.stderr
        assert policy.read_text(encoding="utf-8") == formatted

    @pytest.mark.verify
    def test_policy_format_rejects_invalid_policy(self, bao, tmp_path):
        policy = tmp_path / "broken.hcl"
        invalid = 'path "secret/data/demo" { capabilities = [\n'
        policy.write_text(invalid, encoding="utf-8")
        result = bao("policy", "fmt", str(policy))
        assert result.returncode != 0
        assert "parse policy" in (result.stdout + result.stderr).lower()
        assert policy.read_text(encoding="utf-8") == invalid
