"""Portable aqua CLI installation and offline, non-destructive initialization."""
import os
from pathlib import Path
import subprocess

import pytest

from tests.lib.assertions import (
    assert_config_registers_package_name,
    assert_install_succeeds,
    assert_no_bashrc_modification,
    assert_no_direct_path_modification,
    assert_no_direct_pkg_manager,
    assert_no_exec_xvm,
    assert_required_fields,
    assert_uses_new_api,
    assert_valid_spec,
    assert_valid_type,
    assert_valid_xvm_node_kinds,
    assert_xim_add_succeeds,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG_FILE = "pkgs/a/aqua.lua"
VERSION = "2.66.1"


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


@pytest.fixture
def cli(tmp_path):
    suffix = ".exe" if os.name == "nt" else ""
    subos = Path(xlings_home()) / "subos"
    for name in (os.environ.get("XLINGS_TEST_SUBOS", "current"), "default"):
        shim = subos / name / "bin" / ("aqua" + suffix)
        if shim.is_file():
            break
    else:
        pytest.fail(f"aqua shim missing in {subos}")
    environment = dict(os.environ, XLINGS_HOME=xlings_home(),
                       XLINGS_BIN=str(shim.parent), XLINGS_SUBOS_LIB=str(shim.parent.parent / "lib"))
    for key in tuple(environment):
        if key.startswith("AQUA_"):
            del environment[key]
    for key, directory in {
        "HOME": "home", "USERPROFILE": "home", "APPDATA": "appdata",
        "LOCALAPPDATA": "localappdata", "XDG_CONFIG_HOME": "config",
        "XDG_DATA_HOME": "data", "XDG_CACHE_HOME": "cache", "AQUA_ROOT_DIR": "aqua-root",
    }.items():
        path = tmp_path / directory
        path.mkdir(exist_ok=True)
        environment[key] = str(path)
    # init normally asks GitHub for registry metadata. With networking disabled,
    # upstream uses its bundled registry ref without downloading a registry/tool.
    for key in ("HTTP_PROXY", "HTTPS_PROXY", "ALL_PROXY", "http_proxy", "https_proxy", "all_proxy"):
        environment[key] = "http://127.0.0.1:1"
    environment["NO_PROXY"] = environment["no_proxy"] = ""

    def run(*args):
        result = subprocess.run(
            [str(shim), *map(str, args)], cwd=tmp_path, env=environment,
            stdin=subprocess.DEVNULL, capture_output=True, text=True,
            encoding="utf-8", timeout=30,
        )
        assert result.returncode == 0, result.stdout + result.stderr
        return result.stdout

    return run


class TestStatic:
    @pytest.mark.static
    @pytest.mark.parametrize("check", [
        assert_required_fields, assert_valid_spec, assert_valid_type,
        assert_config_registers_package_name, assert_valid_xvm_node_kinds,
    ])
    def test_metadata(self, meta, check):
        check(meta)


class TestIsolation:
    @pytest.mark.isolation
    @pytest.mark.parametrize("check", [
        assert_no_exec_xvm, assert_no_bashrc_modification,
        assert_no_direct_path_modification, assert_no_direct_pkg_manager,
        assert_uses_new_api,
    ])
    def test_isolation(self, check):
        check(PKG_FILE)


class TestIndex:
    @pytest.mark.index
    def test_register(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test("aqua"), timeout=180)
        namespace = under_test("aqua").split(":", 1)[0]
        version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        install = Path(xlings_home()) / "data" / "xpkgs" / f"{namespace}-x-aqua" / version
        for relative in (
            "aqua.exe" if os.name == "nt" else "aqua", "LICENSE", "README.md",
            "third_party_licenses/github.com/aquaproj/aqua/v2/LICENSE",
        ):
            assert (install / relative).is_file(), install / relative


class TestVerify:
    @pytest.mark.verify
    def test_version_and_help(self, cli):
        assert cli("--version").strip() == "aqua version " + os.environ.get("XLINGS_TEST_VERSION", VERSION)
        assert "Create a configuration file" in cli("init", "--help")

    @pytest.mark.verify
    def test_offline_init_preserves_existing_config(self, cli, tmp_path):
        config = tmp_path / "project.yaml"
        cli("init", "--import-dir", "imports", config)
        generated = config.read_text(encoding="utf-8")
        assert "import_dir: imports" in generated
        assert "- type: standard" in generated
        assert "ref: v" in generated
        custom = generated + "# project-owned content\n"
        config.write_text(custom, encoding="utf-8")
        cli("init", config)
        assert config.read_text(encoding="utf-8") == custom
        assert not list((tmp_path / "aqua-root").iterdir()), "init must not install tools or registries"
        assert not (tmp_path / "aqua.yaml").exists(), "explicit destination must be respected"
