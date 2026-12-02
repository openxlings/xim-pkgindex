"""Keto packaging and offline relationship parsing; never start a server."""
import json
import os
from pathlib import Path
import re
import subprocess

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

PKG = "keto"
PKG_FILE = "pkgs/k/keto.lua"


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


def _bindir():
    subos = Path(xlings_home()) / "subos"
    name = os.environ.get("XLINGS_TEST_SUBOS", "current")
    bindir = subos / name / "bin"
    if name == "current" and not bindir.is_dir():
        bindir = subos / "default" / "bin"
    return bindir


def _executable():
    return "keto.exe" if os.name == "nt" else "keto"


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test(PKG), timeout=300)
        assert (_bindir() / _executable()).is_file(), "Missing Keto xvm shim"


@pytest.fixture
def keto(tmp_path):
    shim = _bindir() / _executable()
    assert shim.is_file(), f"Missing Keto shim: {shim}"
    env = {key: value for key, value in os.environ.items() if not key.startswith("KETO_")}
    env.update(HOME=str(tmp_path), USERPROFILE=str(tmp_path), XDG_CONFIG_HOME=str(tmp_path))

    def run(*args, input=None):
        return subprocess.run(
            [str(shim), *args], input=input, cwd=tmp_path, env=env,
            capture_output=True, text=True, encoding="utf-8", timeout=30,
        )

    return run


class TestVerify:
    @pytest.mark.verify
    def test_version_and_help(self, keto):
        version = keto("version")
        assert version.returncode == 0, version.stdout + version.stderr
        expected = os.environ.get("XLINGS_TEST_VERSION", "26.2.0")
        assert re.search(rf"Version:\s+v{re.escape(expected)}\b", version.stdout), version.stdout
        help_result = keto("--help")
        assert help_result.returncode == 0, help_result.stderr
        assert "relation-tuple" in help_result.stdout, help_result.stdout

    @pytest.mark.verify
    def test_parse_relationships_offline(self, keto):
        result = keto(
            "relation-tuple", "parse", "-f", "-", "--format", "json",
            input="// comment\n\ndocuments:readme#view@alice\n"
                  "documents:readme#edit@groups:editors#member\n",
        )
        assert result.returncode == 0, result.stdout + result.stderr
        assert json.loads(result.stdout) == [
            {"namespace": "documents", "object": "readme", "relation": "view", "subject_id": "alice"},
            {"namespace": "documents", "object": "readme", "relation": "edit",
             "subject_set": {"namespace": "groups", "object": "editors", "relation": "member"}},
        ]

    @pytest.mark.verify
    def test_reject_malformed_relationship_offline(self, keto):
        result = keto(
            "relation-tuple", "parse", "-f", "-", "--format", "json",
            input="not a relation\n",
        )
        assert result.returncode != 0
        assert "malformed string input" in result.stdout + result.stderr


class TestUninstall:
    @pytest.mark.lifecycle
    def test_remove_payload_registration_and_shim(self):
        assert_uninstall_succeeds(under_test(PKG))
        bindir = _bindir()
        assert not os.path.lexists(bindir / _executable()), "Keto shim leaked after uninstall"
        state = json.loads((bindir.parent / ".xlings.json").read_text(encoding="utf-8"))
        assert PKG not in (state.get("workspace") or {}), "Keto xvm registration leaked"
        assert not list((Path(xlings_home()) / "data" / "xpkgs").glob(f"*-x-{PKG}/*/{_executable()}"))
