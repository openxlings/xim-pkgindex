"""Permify packaging, offline authorization-model AST, and removal checks."""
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

PKG = "permify"
PKG_FILE = "pkgs/p/permify.lua"
VERSION = "1.7.6"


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

    @pytest.mark.static
    def test_license(self, meta):
        # Upstream's GoReleaser metadata still says Apache; the shipped LICENSE is AGPL.
        assert re.search(r'licenses\s*=\s*\{\s*"AGPL-3\.0"\s*\}', meta.raw_content)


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
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.xvm",
            "xim.pkgindex.payload", "xim.pkgindex.shell", "xim.pkgindex.winpath",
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


def _locations():
    home = Path(xlings_home())
    subos = os.environ.get("XLINGS_TEST_SUBOS", "current")
    if subos == "current" and not (home / "subos/current/bin").is_dir():
        subos = "default"
    suffix = ".exe" if os.name == "nt" else ""
    namespace = under_test(PKG).split(":", 1)[0]
    version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
    payload = home / "data/xpkgs" / f"{namespace}-x-{PKG}" / version
    return home / "subos" / subos, payload, "permify" + suffix


@pytest.fixture
def permify(tmp_path):
    subos, payload, executable = _locations()
    shim = subos / "bin" / executable
    assert shim.is_file(), f"Missing Permify shim: {shim}"
    for filename in (executable, "LICENSE", "README.md"):
        assert (payload / filename).is_file(), f"Missing payload: {payload / filename}"
    assert "GNU AFFERO GENERAL PUBLIC LICENSE" in (payload / "LICENSE").read_text(encoding="utf-8")
    registry = json.loads((subos / ".xlings.json").read_text(encoding="utf-8"))
    node = registry["workspace"][PKG]
    assert node["active"] in node["installed"]
    env = {k: v for k, v in os.environ.items() if not k.startswith("PERMIFY_")}
    env.update(HOME=str(tmp_path), USERPROFILE=str(tmp_path), XDG_CONFIG_HOME=str(tmp_path))

    def run(*args):
        return subprocess.run(
            [str(shim), *args], cwd=tmp_path, env=env, capture_output=True,
            text=True, encoding="utf-8", errors="replace", timeout=30,
        )

    return run


class TestVerify:
    @pytest.mark.verify
    def test_version_and_help(self, permify):
        result = permify("version")
        assert result.returncode == 0, result.stdout + result.stderr
        assert result.stdout.strip() == "v" + os.environ.get("XLINGS_TEST_VERSION", VERSION)
        result = permify("--help")
        assert result.returncode == 0, result.stdout + result.stderr
        assert "validate" in result.stdout and "ast" in result.stdout

    @pytest.mark.verify
    def test_offline_authorization_ast(self, permify, tmp_path):
        schema = tmp_path / "model.yaml"
        original = (
            "schema: |\n"
            "  entity user {}\n"
            "  entity document {\n"
            "    relation owner @user\n"
            "    permission view = owner\n"
            "  }\n"
        )
        schema.write_text(original, encoding="utf-8")
        # Relative paths also work with upstream's URL parser on Windows.
        result = permify("ast", schema.name, "--pretty")
        assert result.returncode == 0, result.stdout + result.stderr
        definitions = json.loads(result.stdout)["entityDefinitions"]
        assert definitions["user"]["name"] == "user"
        document = definitions["document"]
        assert document["relations"]["owner"]["relationReferences"] == [{"type": "user"}]
        view = document["permissions"]["view"]
        assert view["child"]["leaf"]["computedUserSet"]["relation"] == "owner"
        assert schema.read_text(encoding="utf-8") == original

    @pytest.mark.verify
    def test_offline_ast_rejects_invalid_model(self, permify, tmp_path):
        schema = tmp_path / "invalid.yaml"
        original = "schema: |\n  entity document { invalid }\n"
        schema.write_text(original, encoding="utf-8")
        result = permify("ast", schema.name)
        assert result.returncode != 0
        assert "expected token" in result.stderr, result.stdout + result.stderr
        assert schema.read_text(encoding="utf-8") == original


class TestUninstall:
    @pytest.mark.lifecycle
    def test_remove_payload_shim_and_registration(self):
        subos, payload, executable = _locations()
        assert_uninstall_succeeds(under_test(PKG, os.environ.get("XLINGS_TEST_VERSION", VERSION)))
        assert not payload.exists(), f"Payload remains: {payload}"
        assert not os.path.lexists(subos / "bin" / executable), "Permify shim remains"
        registry = json.loads((subos / ".xlings.json").read_text(encoding="utf-8"))
        assert PKG not in (registry.get("workspace") or {}), "Permify registration remains"
