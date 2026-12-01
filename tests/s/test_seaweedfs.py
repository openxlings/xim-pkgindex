"""SeaweedFS: verify the weed CLI without starting network or storage services."""
import os
from pathlib import Path
import re
import shutil
import subprocess
import tomllib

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
    assert_xvm_registered,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg
from tests.lib.xvm_client import XvmClient

PKG = "seaweedfs"
PKG_FILE = "pkgs/s/seaweedfs.lua"
VERSION = "4.55"
REPO = Path(__file__).resolve().parents[2]


def _xlings(*args: str, timeout: int = 240) -> str:
    suffix = ".exe" if os.name == "nt" else ""
    native = Path(xlings_home()) / "bin" / ("xlings" + suffix)
    command = str(native) if native.is_file() else shutil.which("xlings")
    assert command, "xlings is required for index and lifecycle checks"
    result = subprocess.run(
        [command, *args], capture_output=True, text=True,
        encoding="utf-8", errors="replace", timeout=timeout,
    )
    output = result.stdout + result.stderr
    assert result.returncode == 0 and "[error]" not in output.lower(), output
    return output


def _shim() -> Path:
    suffix = ".exe" if os.name == "nt" else ""
    subos = Path(xlings_home()) / "subos"
    for name in (os.environ.get("XLINGS_TEST_SUBOS", "current"), "default"):
        candidate = subos / name / "bin" / ("weed" + suffix)
        if candidate.exists() or candidate.is_symlink():
            return candidate
    return subos / os.environ.get("XLINGS_TEST_SUBOS", "current") / "bin" / ("weed" + suffix)


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_required_fields(self, meta):
        assert_required_fields(meta)

    @pytest.mark.static
    def test_spec(self, meta):
        assert_valid_spec(meta)
        assert meta.spec == "2"

    @pytest.mark.static
    def test_type(self, meta):
        assert_valid_type(meta)

    @pytest.mark.static
    def test_no_typos(self):
        assert_no_typos(PKG_FILE)

    @pytest.mark.static
    def test_registration_contract(self, meta):
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)
        assert meta.programs == ["weed"]
        assert set(meta.platforms) == {"linux", "macosx", "windows"}


class TestIsolation:
    @pytest.mark.isolation
    def test_no_exec_xvm(self):
        assert_no_exec_xvm(PKG_FILE)

    @pytest.mark.isolation
    def test_no_profiles(self):
        assert_no_bashrc_modification(PKG_FILE)

    @pytest.mark.isolation
    def test_no_path_mutation(self):
        assert_no_direct_path_modification(PKG_FILE)

    @pytest.mark.isolation
    def test_no_host_package_manager(self):
        assert_no_direct_pkg_manager(PKG_FILE)

    @pytest.mark.isolation
    def test_public_apis(self):
        assert_uses_new_api(PKG_FILE)


class TestIndex:
    @pytest.mark.index
    def test_register(self):
        _xlings("config", "--add-xpkg", str(REPO / PKG_FILE), timeout=45)

    @pytest.mark.index
    def test_search(self):
        assert PKG in _xlings("search", PKG, timeout=45)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        _xlings("install", under_test(PKG, version), "-y")
        assert _shim().is_file(), "The package must provide weed, not a seaweedfs shim"


@pytest.fixture
def program():
    shim = _shim()
    assert shim.is_file(), f"Missing weed shim: {shim}"
    return str(shim)


class TestVerify:
    @pytest.mark.verify
    def test_version(self, program, tmp_path):
        result = subprocess.run(
            [program, "version"], cwd=tmp_path,
            capture_output=True, text=True, timeout=20,
        )
        output = result.stdout + result.stderr
        assert result.returncode == 0, output
        version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        assert re.search(r"\bversion\s+\S+\s+" + re.escape(version) + r"\s", output), output
        assert not list(tmp_path.iterdir()), "Version query must not create state"

    @pytest.mark.verify
    @pytest.mark.parametrize("config", ["filer", "security"])
    def test_offline_configuration_generation(self, program, tmp_path, config):
        # Scaffold renders embedded TOML only: no listener, server, or database.
        result = subprocess.run(
            [program, "scaffold", f"-config={config}", f"-output={tmp_path}"],
            cwd=tmp_path, capture_output=True, text=True, timeout=20,
        )
        assert result.returncode == 0, result.stdout + result.stderr
        target = tmp_path / f"{config}.toml"
        document = tomllib.loads(target.read_text(encoding="utf-8"))
        if config == "filer":
            assert document["leveldb2"]["enabled"] is True
            assert document["leveldb2"]["dir"] == "./filerldb2"
        else:
            assert document["jwt"]["signing"]["expires_after_seconds"] > 0
            assert "cert" in document["grpc"]["filer"]
        assert set(tmp_path.iterdir()) == {target}, "Scaffold created unexpected storage state"

    @pytest.mark.verify
    def test_invalid_configuration_rejected(self, program, tmp_path):
        result = subprocess.run(
            [program, "scaffold", "-config=not-a-configuration", f"-output={tmp_path}"],
            cwd=tmp_path, capture_output=True, text=True, timeout=20,
        )
        assert result.returncode != 0, "An unknown configuration must not succeed"
        assert "need a valid -config option" in result.stdout + result.stderr
        assert not list(tmp_path.iterdir())

    @pytest.mark.verify
    def test_command_registered(self):
        assert_xvm_registered("weed")

    @pytest.mark.verify
    def test_package_group_registered(self):
        assert_xvm_registered(PKG)


class TestUninstall:
    @pytest.mark.lifecycle
    def test_remove(self):
        shim = _shim()
        _xlings("remove", under_test(PKG), "-y")
        assert not shim.exists() and not shim.is_symlink(), "weed shim survived uninstall"
        assert not XvmClient.is_registered("weed"), "weed registration survived uninstall"
        assert not XvmClient.is_registered(PKG), "Package group survived uninstall"