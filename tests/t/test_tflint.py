"""TFLint recipe contract and offline bundled Terraform language checks."""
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
    assert_uses_new_api,
    assert_valid_spec,
    assert_valid_type,
    assert_xim_add_succeeds,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "tflint"
PKG_FILE = "pkgs/t/tflint.lua"
VERSION = "0.66.0"


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


@pytest.mark.static
class TestStatic:
    def test_metadata(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_no_typos(PKG_FILE)
        assert meta.name == PKG
        assert meta.spec == "2"
        assert meta.programs == [PKG]
        assert meta.has_xvm_enable
        assert meta.has_installed and meta.has_install and meta.has_uninstall
        assert_config_registers_package_name(meta)
        assert 'licenses = {"MPL-2.0"}' in meta.raw_content

    def test_official_five_target_matrix(self, meta):
        assert set(meta.platforms) == {"linux", "macosx", "windows"}
        resources = meta.raw_content.split("    xpm = {", 1)[1].split('\nimport(', 1)[0]
        assert len(re.findall(r'"[a-f0-9]{64}"', resources)) == 5
        assert resources.count('["latest"] = { ref = "' + VERSION + '" }') == 3
        base = "https://github.com/terraform-linters/tflint/releases/download/"
        for platform, archs in (("linux", ("amd64", "arm64")),
                               ("darwin", ("amd64", "arm64")),
                               ("windows", ("amd64",))):
            assert base + "v${version}/tflint_" + platform + "_${arch_alias}.zip" in resources
            for arch in archs:
                assert base + "${tag}/tflint_" + platform + "_" + arch + ".zip" in meta.raw_content
        windows = resources.split("        windows = {", 1)[1]
        assert "aarch64" not in windows
        assert "xlings-res" not in meta.raw_content


@pytest.mark.isolation
class TestIsolation:
    @pytest.mark.parametrize("check", [
        assert_no_exec_xvm,
        assert_no_bashrc_modification,
        assert_no_direct_path_modification,
        assert_no_direct_pkg_manager,
        assert_uses_new_api,
    ])
    def test_isolation(self, check):
        check(PKG_FILE)

    def test_native_api_boundary(self, meta):
        assert set(meta.imports) == {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.system",
            "xim.libxpkg.xvm", "xim.pkgindex.payload",
        }
        assert not re.search(r"\b(?:path\.|is_host\(|os\.host\(|raise\()", meta.raw_content)
        assert not re.search(r"\bdeps\s*=", meta.raw_content)
        assert ".tflint.hcl" not in meta.raw_content
        assert "--init" not in meta.raw_content


@pytest.mark.index
class TestIndex:
    def test_register(self):
        assert_xim_add_succeeds(PKG_FILE)


def _payload_dir():
    namespace = under_test(PKG).split(":", 1)[0]
    version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
    return Path(xlings_home()) / "data" / "xpkgs" / f"{namespace}-x-{PKG}" / version


def _shim():
    root = Path(xlings_home()) / "subos"
    subos = os.environ.get("XLINGS_TEST_SUBOS")
    candidates = [root / subos] if subos else [root / "current", root / "default"]
    suffix = ".exe" if os.name == "nt" else ""
    for candidate in candidates:
        path = candidate / "bin" / (PKG + suffix)
        if path.is_file():
            return path
    pytest.fail(f"No TFLint shim in {candidates}")


def _run(tmp_path, *args):
    home = tmp_path / "home"
    home.mkdir(exist_ok=True)
    env = os.environ.copy()
    for key in ("HOME", "USERPROFILE", "APPDATA", "LOCALAPPDATA", "XDG_CONFIG_HOME", "XDG_CACHE_HOME", "XDG_DATA_HOME"):
        env[key] = str(home)
    env["TFLINT_PLUGIN_DIR"] = str(home / "plugins")
    return subprocess.run(
        [str(_shim()), *args], cwd=tmp_path, env=env,
        capture_output=True, text=True, encoding="utf-8", timeout=30,
    )


@pytest.mark.lifecycle
class TestLifecycle:
    def test_install(self):
        assert_install_succeeds(under_test(PKG), timeout=180)
        suffix = ".exe" if os.name == "nt" else ""
        assert (_payload_dir() / (PKG + suffix)).is_file()


@pytest.mark.verify
class TestVerify:
    def test_version_and_bundled_rules(self, tmp_path):
        result = _run(tmp_path, "--version")
        assert result.returncode == 0, result.stdout + result.stderr
        expected = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        assert f"TFLint version {expected}" in result.stdout
        assert "ruleset.terraform" in result.stdout and "-bundled" in result.stdout

    def test_help(self, tmp_path):
        result = _run(tmp_path, "--help")
        assert result.returncode == 0, result.stdout + result.stderr
        assert "--enable-rule" in result.stdout
        assert "--config" in result.stdout

    def test_offline_unused_variable_then_clean(self, tmp_path):
        home = tmp_path / "home"
        home.mkdir()
        user_config = home / ".tflint.hcl"
        original = "# Existing user config must not be changed.\n"
        user_config.write_text(original, encoding="utf-8")
        config = tmp_path / "lint.hcl"
        config.write_text("", encoding="utf-8")
        terraform = tmp_path / "main.tf"
        terraform.write_text('variable "unused" {\n  type = string\n}\n', encoding="utf-8")
        args = ("--config=" + str(config), "--only=terraform_unused_declarations", "--format=json")
        result = _run(tmp_path, *args)
        assert result.returncode == 2, result.stdout + result.stderr
        report = json.loads(result.stdout)
        assert report["errors"] == []
        assert len(report["issues"]) == 1
        issue = report["issues"][0]
        assert issue["rule"]["name"] == "terraform_unused_declarations"
        assert 'variable "unused" is declared but not used' in issue["message"]
        assert issue["range"]["filename"] == "main.tf"
        assert issue["range"]["start"]["line"] == 1
        terraform.write_text('output "answer" {\n  value = 42\n}\n', encoding="utf-8")
        result = _run(tmp_path, *args)
        assert result.returncode == 0, result.stdout + result.stderr
        assert json.loads(result.stdout) == {"issues": [], "errors": []}
        assert user_config.read_text(encoding="utf-8") == original
        assert not (home / "plugins").exists()

    def test_registration(self):
        subos = _shim().parent.parent
        workspace = json.loads((subos / ".xlings.json").read_text(encoding="utf-8"))["workspace"]
        node = workspace[PKG]
        assert node["active"] in node["installed"]
