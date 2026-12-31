"""terraform-docs resources, isolated lifecycle and offline module rendering."""
import json
import os
from pathlib import Path
import platform
import re
import shutil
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
)
from tests.lib.platform_utils import under_test
from tests.lib.xlings_client import place_client
from tests.lib.xpkg_parser import parse_xpkg

PKG = "terraform-docs"
VERSION = os.environ.get("XLINGS_TEST_VERSION", "0.25.1")
ROOT = Path(__file__).resolve().parents[2]
RECIPE = ROOT / "pkgs/t/terraform-docs.lua"
SUPPORTED = pytest.mark.skipif(
    platform.system() not in ("Linux", "Darwin", "Windows")
    or platform.machine().lower() not in ("x86_64", "amd64", "aarch64", "arm64"),
    reason="Official archives support Linux/macOS/Windows x86_64/aarch64",
)


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(str(RECIPE))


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
        assert meta.has_installed and meta.has_install and meta.has_config and meta.has_uninstall
        assert meta.has_xvm_enable

    @pytest.mark.static
    def test_registration(self, meta):
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)

    @pytest.mark.static
    def test_no_typos(self):
        assert_no_typos(str(RECIPE))


class TestIsolation:
    @pytest.mark.isolation
    @pytest.mark.parametrize("assertion", [
        assert_no_exec_xvm,
        assert_no_bashrc_modification,
        assert_no_direct_path_modification,
        assert_no_direct_pkg_manager,
        assert_uses_new_api,
    ])
    def test_no_host_mutations(self, assertion):
        assertion(str(RECIPE))

    @pytest.mark.isolation
    def test_portable_hook_apis(self, meta):
        assert set(meta.imports) <= {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.xvm",
            "xim.pkgindex.payload", "xim.pkgindex.shell",
        }
        assert not re.search(r"\b(?:path\.|os\.host\(|is_host\(|raise\(|core\.)", meta.raw_content)


@pytest.fixture(scope="module")
def isolated_client(tmp_path_factory):
    executable = shutil.which("xlings")
    if not executable:
        pytest.skip("xlings is required for native package verification")
    work = tmp_path_factory.mktemp("terraform-docs")
    home = work / "xlings"
    user_home = work / "home"
    user_home.mkdir()
    manager = home / "bin" / ("xlings.exe" if os.name == "nt" else "xlings")
    manager.parent.mkdir(parents=True)
    place_client(manager.parent.parent)
    env = {key: value for key, value in os.environ.items()
           if not key.startswith(("XLINGS_", "XVM_", "XIM_", "TF_DOCS_"))}
    env.update(
        XLINGS_HOME=str(home), XLINGS_ACTIVE_SUBOS="default",
        HOME=str(user_home), USERPROFILE=str(user_home),
        XDG_CONFIG_HOME=str(work / "config"), XDG_DATA_HOME=str(work / "data"),
        XDG_CACHE_HOME=str(work / "cache"), XDG_STATE_HOME=str(work / "state"),
    )
    env["PATH"] = str(manager.parent) + os.pathsep + env.get("PATH", "")

    def run(*args):
        result = subprocess.run(
            [str(manager), *args], env=env, cwd=work,
            text=True, capture_output=True, timeout=180,
        )
        assert result.returncode == 0, result.stdout + result.stderr
        return result.stdout + result.stderr

    run("self", "init", "--home", str(home), "--agent")
    run("config", "--add-xpkg", str(RECIPE))
    # Shared index modules must be real code, not the runtime's unknown-module stub.
    for index in ("xim-pkgindex", "xim-pkgindex-local"):
        shutil.copytree(ROOT / "libs", home / "data" / index / "libs", dirs_exist_ok=True)
    archives = os.environ.get("TERRAFORM_DOCS_TEST_ARCHIVES")
    if archives:
        run("config", "--add-archives", archives)
    yield work, home, env, run
    local_recipe = home / "data/xim-pkgindex-local/pkgs/t/terraform-docs.lua"
    if local_recipe.is_file():
        run("config", "--remove-xpkg", PKG)
        assert not local_recipe.exists(), "Local recipe registration survived cleanup"


@SUPPORTED
class TestIndex:
    @pytest.mark.index
    def test_register_and_search(self, isolated_client):
        _, home, _, run = isolated_client
        target = under_test(PKG, home=str(home))
        assert PKG in run("search", target)
        namespace = target.split(":", 1)[0]
        index = "xim-pkgindex-local" if namespace == "local" else "xim-pkgindex"
        assert (home / "data" / index / "pkgs/t/terraform-docs.lua").is_file()


def _workspace(home):
    registry = home / "subos/default/.xlings.json"
    document = json.loads(registry.read_text(encoding="utf-8"))
    workspace = document.get("workspace")
    assert workspace is None or isinstance(workspace, dict)
    return workspace or {}


@pytest.fixture(scope="module")
def installed_tool(isolated_client):
    work, home, env, run = isolated_client
    target = under_test(PKG, VERSION, home=str(home))
    namespace = target.split(":", 1)[0]
    payload = home / "data/xpkgs" / (namespace + "-x-" + PKG) / VERSION
    exe = PKG + (".exe" if os.name == "nt" else "")
    shim = home / "subos/default/bin" / exe
    try:
        run("install", target, "-y")
        for filename in (exe, "LICENSE", "README.md"):
            assert (payload / filename).is_file(), "Missing payload: " + filename
        assert shim.is_file(), "Installation did not create the command shim"
        assert shim.resolve().is_relative_to(home), "Command shim escapes the isolated home"
        node = _workspace(home)[PKG]
        assert node["active"] in node["installed"]
        assert PKG in run("list", PKG)
        yield work, env, shim
    finally:
        run("remove", target, "-y")
        assert not payload.exists(), "Uninstall left the package payload"
        assert not shim.exists() and not shim.is_symlink(), "Uninstall left the command shim"
        assert PKG not in _workspace(home), "Uninstall left the xvm registration"


@SUPPORTED
class TestLifecycle:
    @pytest.mark.lifecycle
    def test_version_and_help(self, installed_tool):
        work, env, shim = installed_tool
        for option, expected in (("--version", VERSION), ("--help", "markdown")):
            result = subprocess.run(
                [str(shim), option], env=env, cwd=work,
                capture_output=True, text=True, timeout=10,
            )
            assert result.returncode == 0, result.stdout + result.stderr
            assert expected in result.stdout + result.stderr


MODULE = '''variable "name" {
  description = "Name for the generated greeting"
  type        = string
}

variable "region" {
  description = "Deployment region"
  type        = string
  default     = "us-east-1"
}

output "greeting" {
  description = "Rendered greeting"
  value       = "Hello ${var.name} in ${var.region}"
}
'''


@SUPPORTED
class TestVerify:
    @pytest.mark.verify
    @pytest.mark.parametrize("formatter", [("markdown", "table"), ("json",)])
    def test_renders_module_without_terraform_or_file_writes(self, installed_tool, tmp_path, formatter):
        _, env, shim = installed_tool
        module = tmp_path / "module"
        module.mkdir()
        source = module / "main.tf"
        source.write_text(MODULE, encoding="utf-8")
        result = subprocess.run(
            [str(shim), *formatter, "--lockfile=false", str(module)],
            env=env, cwd=tmp_path, capture_output=True, text=True, timeout=10,
        )
        assert result.returncode == 0, result.stdout + result.stderr
        if formatter[0] == "json":
            document = json.loads(result.stdout)
            inputs = {item["name"]: item for item in document["inputs"]}
            assert inputs["name"]["description"] == "Name for the generated greeting"
            assert inputs["name"]["type"] == "string"
            assert inputs["name"]["required"] is True
            assert inputs["region"]["default"] == "us-east-1"
            assert inputs["region"]["description"] == "Deployment region"
            assert inputs["region"]["required"] is False
            outputs = {item["name"]: item for item in document["outputs"]}
            assert outputs["greeting"]["description"] == "Rendered greeting"
        else:
            assert "## Inputs" in result.stdout and "## Outputs" in result.stdout
            for text in ("Name for the generated greeting", "Deployment region", "us-east-1",
                         "Rendered greeting", "input_name", "input_region", "output_greeting"):
                assert text in result.stdout
        assert source.read_text(encoding="utf-8") == MODULE
        assert sorted(path.name for path in module.iterdir()) == ["main.tf"]
