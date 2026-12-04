"""Standalone Compose installation and daemon-free configuration checks."""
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
    assert_no_typos,
    assert_required_fields,
    assert_uses_new_api,
    assert_valid_spec,
    assert_valid_type,
    assert_valid_xvm_node_kinds,
    assert_xim_add_succeeds,
    assert_xvm_registered,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "docker-compose"
PKG_FILE = "pkgs/d/docker-compose.lua"
RELEASE_VERSION = "5.8.1"


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


@pytest.fixture
def compose(monkeypatch, tmp_path):
    subos = os.environ.get("XLINGS_TEST_SUBOS")
    if not subos:
        current = Path(xlings_home()) / "subos" / "current" / ".xlings.json"
        subos = "current" if current.is_file() else "default"
        monkeypatch.setenv("XLINGS_TEST_SUBOS", subos)
    suffix = ".exe" if os.name == "nt" else ""
    binary = Path(xlings_home()) / "subos" / subos / "bin" / (PKG + suffix)
    assert binary.is_file(), f"Missing installed Compose shim: {binary}"
    home = tmp_path / "home"
    home.mkdir()
    env = dict(os.environ)
    env.update({
        "HOME": str(home),
        "USERPROFILE": str(home),
        "XDG_CONFIG_HOME": str(home / "config"),
        "DOCKER_CONFIG": str(home / "docker"),
        "DOCKER_HOST": "tcp://127.0.0.1:1",
        "COMPOSE_DISABLE_ENV_FILE": "1",
        "COMPOSE_TEST_MESSAGE": "isolated-compose-smoke",
    })

    def run(*args):
        result = subprocess.run(
            [str(binary), *args], cwd=tmp_path, env=env,
            text=True, capture_output=True, timeout=20,
        )
        assert result.returncode == 0, result.stdout + result.stderr
        return result.stdout

    return run


@pytest.fixture
def compose_file(tmp_path):
    fixture = tmp_path / "compose.yaml"
    fixture.write_text(
        "services:\n"
        "  app:\n"
        "    image: busybox:1.37\n"
        "    command: [echo, '${COMPOSE_TEST_MESSAGE}']\n"
        "    environment:\n"
        "      MESSAGE: '${COMPOSE_TEST_MESSAGE}'\n",
        encoding="utf-8",
    )
    return str(fixture)


class TestStatic:
    @pytest.mark.static
    def test_required_fields(self, meta):
        assert_required_fields(meta)

    @pytest.mark.static
    def test_valid_spec(self, meta):
        assert_valid_spec(meta)

    @pytest.mark.static
    def test_valid_type(self, meta):
        assert_valid_type(meta)

    @pytest.mark.static
    def test_no_typos(self):
        assert_no_typos(PKG_FILE)

    @pytest.mark.static
    def test_registration(self, meta):
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)


class TestIsolation:
    @pytest.mark.isolation
    def test_no_exec_xvm(self):
        assert_no_exec_xvm(PKG_FILE)

    @pytest.mark.isolation
    def test_no_shell_profile(self):
        assert_no_bashrc_modification(PKG_FILE)

    @pytest.mark.isolation
    def test_no_path_modification(self):
        assert_no_direct_path_modification(PKG_FILE)

    @pytest.mark.isolation
    def test_no_host_package_manager(self):
        assert_no_direct_pkg_manager(PKG_FILE)

    @pytest.mark.isolation
    def test_modern_api(self):
        assert_uses_new_api(PKG_FILE)


class TestIndex:
    @pytest.mark.index
    def test_add(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test(PKG, RELEASE_VERSION))


class TestVerify:
    @pytest.mark.verify
    def test_registration(self, compose):
        assert_xvm_registered(PKG)

    @pytest.mark.verify
    def test_version(self, compose):
        assert compose("version", "--short").strip().removeprefix("v") == RELEASE_VERSION

    @pytest.mark.verify
    def test_config_interpolation_without_daemon(self, compose, compose_file):
        result = compose(
            "--project-name", "xim-compose-smoke", "--file", compose_file,
            "config", "--format", "json",
        )
        config = json.loads(result)
        assert config["name"] == "xim-compose-smoke"
        app = config["services"]["app"]
        assert app["image"] == "busybox:1.37"
        assert app["command"] == ["echo", "isolated-compose-smoke"]
        assert app["environment"]["MESSAGE"] == "isolated-compose-smoke"

    @pytest.mark.verify
    def test_config_services_without_daemon(self, compose, compose_file):
        result = compose(
            "--project-name", "xim-compose-smoke", "--file", compose_file,
            "config", "--services",
        )
        assert result.splitlines() == ["app"]
