"""Portable Arduino CLI installation and offline configuration round-trip."""
import json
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

PKG_FILE = "pkgs/a/arduino-cli.lua"
VERSION = "1.6.0"


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


@pytest.fixture
def cli(tmp_path):
    suffix = ".exe" if os.name == "nt" else ""
    subos = Path(xlings_home()) / "subos"
    for name in (os.environ.get("XLINGS_TEST_SUBOS", "current"), "default"):
        shim = subos / name / "bin" / ("arduino-cli" + suffix)
        if shim.is_file():
            break
    else:
        pytest.fail(f"Arduino CLI shim missing in {subos}")
    environment = dict(os.environ, XLINGS_HOME=xlings_home(),
                       XLINGS_BIN=str(shim.parent), XLINGS_SUBOS_LIB=str(shim.parent.parent / "lib"))
    for variable, directory in {
        "HOME": "home", "USERPROFILE": "home", "APPDATA": "appdata",
        "LOCALAPPDATA": "localappdata", "XDG_CONFIG_HOME": "config",
        "ARDUINO_DIRECTORIES_DATA": "data",
        "ARDUINO_DIRECTORIES_DOWNLOADS": "downloads",
        "ARDUINO_DIRECTORIES_USER": "sketchbook",
    }.items():
        path = tmp_path / directory
        path.mkdir(exist_ok=True)
        environment[variable] = str(path)

    def run(*args):
        result = subprocess.run(
            [str(shim), *map(str, args)], cwd=tmp_path, env=environment,
            stdin=subprocess.DEVNULL, capture_output=True, text=True,
            encoding="utf-8", timeout=15,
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
        assert_install_succeeds(under_test("arduino-cli"), timeout=180)
        namespace = under_test("arduino-cli").split(":", 1)[0]
        version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        install = Path(xlings_home()) / "data" / "xpkgs" / f"{namespace}-x-arduino-cli" / version
        exe = "arduino-cli.exe" if os.name == "nt" else "arduino-cli"
        assert (install / exe).is_file(), install
        assert (install / "LICENSE.txt").is_file(), install


class TestVerify:
    @pytest.mark.verify
    def test_version(self, cli):
        version = json.loads(cli("version", "--format", "json"))
        assert version["Application"] == "arduino-cli"
        assert version["VersionString"] == os.environ.get("XLINGS_TEST_VERSION", VERSION)

    @pytest.mark.verify
    def test_offline_configuration_roundtrip(self, cli, tmp_path):
        config = tmp_path / "arduino-cli.yaml"
        cli("config", "init", "--dest-file", config)
        url = "https://example.invalid/package_test_index.json"
        cli("--config-file", config, "config", "set", "board_manager.additional_urls", url)
        result = json.loads(cli("--config-file", config, "config", "dump", "--json"))
        assert result["config"]["board_manager"]["additional_urls"] == [url]
        assert config.is_file()
        # Arduino records a local installation ID even for config commands.
        artifacts = {path.name for path in (tmp_path / "data").iterdir()}
        assert artifacts <= {"inventory.yaml"}, "Configuration must not fetch indexes or cores"
        assert not list((tmp_path / "downloads").iterdir()), "Configuration must remain offline"
