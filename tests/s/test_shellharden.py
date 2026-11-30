"""Verify quoting transformations without ever executing the shell fixture."""
import os
from pathlib import Path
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
    assert_xvm_registered,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg
from tests.lib.xvm_client import XvmClient

PKG = "shellharden"
PKG_FILE = "pkgs/s/shellharden.lua"
VERSION = "4.3.2"
REPO = Path(__file__).resolve().parents[2]
UNSAFE = "#!/bin/bash\nprintf '%s\\n' $value\n"
QUOTED = "#!/bin/bash\nprintf '%s\\n' \"$value\"\n"


def _xlings(*args):
    suffix = ".exe" if os.name == "nt" else ""
    native = Path(xlings_home()) / "bin" / ("xlings" + suffix)
    command = str(native) if native.is_file() else shutil.which("xlings")
    assert command, "xlings is required for index and lifecycle checks"
    result = subprocess.run(
        [command, *args, "--agent"], capture_output=True, text=True,
        encoding="utf-8", errors="replace", timeout=180,
    )
    output = result.stdout + result.stderr
    assert result.returncode == 0 and "[error]" not in output.lower(), output
    return output


def _shim():
    suffix = ".exe" if os.name == "nt" else ""
    subos = Path(xlings_home()) / "subos"
    for name in (os.environ.get("XLINGS_TEST_SUBOS", "current"), "default"):
        candidate = subos / name / "bin" / (PKG + suffix)
        if candidate.exists() or candidate.is_symlink():
            return candidate
    return subos / "current" / "bin" / (PKG + suffix)


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_metadata(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert meta.spec == "2"
        assert_valid_type(meta)
        assert_no_typos(PKG_FILE)
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)
        assert meta.programs == [PKG]
        assert set(meta.platforms) == {"linux", "macosx", "windows"}


class TestIsolation:
    @pytest.mark.isolation
    def test_subos_compliance(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)


class TestIndex:
    @pytest.mark.index
    def test_register_and_search(self):
        _xlings("config", "--add-xpkg", str(REPO / PKG_FILE))
        assert PKG in _xlings("search", PKG)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        _xlings("install", under_test(PKG, version), "--yes")
        assert _shim().is_file(), "The install must create a working program shim"
        suffix = ".exe" if os.name == "nt" else ""
        payloads = list((Path(xlings_home()) / "data" / "xpkgs").glob(
            f"*-x-{PKG}/{version}/{PKG}{suffix}"
        ))
        assert payloads and all(path.is_file() for path in payloads)
        if os.name == "nt":
            assert all((path.parent / "vcruntime140.dll").is_file() for path in payloads)


@pytest.fixture
def program():
    shim = _shim()
    assert shim.is_file(), f"Missing shellharden shim: {shim}"
    return str(shim)


class TestVerify:
    @pytest.mark.verify
    def test_version_and_registration(self, program):
        result = subprocess.run(
            [program, "--version"], capture_output=True, text=True, timeout=20,
        )
        assert result.returncode == 0, result.stdout + result.stderr
        assert result.stdout.strip() == os.environ.get("XLINGS_TEST_VERSION", VERSION)
        assert_xvm_registered(PKG)

    @pytest.mark.verify
    def test_quote_transform_and_check(self, program, tmp_path):
        # These bytes are input data only: no shell is invoked, even for validation.
        source = tmp_path / "unsafe.sh"
        source.write_bytes(UNSAFE.encode("utf-8"))
        transform = subprocess.run(
            [program, "--transform", str(source)], cwd=tmp_path,
            capture_output=True, text=True, timeout=20,
        )
        assert transform.returncode == 0, transform.stdout + transform.stderr
        assert transform.stdout == QUOTED
        assert transform.stderr == ""
        assert source.read_bytes() == UNSAFE.encode("utf-8"), "--transform rewrote its input"

        unsafe = subprocess.run(
            [program, "--check", str(source)], cwd=tmp_path,
            capture_output=True, text=True, timeout=20,
        )
        assert unsafe.returncode == 2, unsafe.stdout + unsafe.stderr
        assert unsafe.stdout == unsafe.stderr == ""
        assert source.read_bytes() == UNSAFE.encode("utf-8"), "--check rewrote its input"

        safe = subprocess.run(
            [program, "--check", ""], input=transform.stdout, cwd=tmp_path,
            capture_output=True, text=True, timeout=20,
        )
        assert safe.returncode == 0, safe.stdout + safe.stderr
        assert safe.stdout == safe.stderr == ""
        idempotent = subprocess.run(
            [program, "--transform", ""], input=transform.stdout, cwd=tmp_path,
            capture_output=True, text=True, timeout=20,
        )
        assert idempotent.returncode == 0, idempotent.stdout + idempotent.stderr
        assert idempotent.stdout == QUOTED and idempotent.stderr == ""
        assert set(tmp_path.iterdir()) == {source}, "Quoting/checking created unexpected state"


class TestUninstall:
    @pytest.mark.lifecycle
    def test_remove(self):
        shim = _shim()
        _xlings("remove", under_test(PKG), "--yes")
        assert not shim.exists() and not shim.is_symlink(), "Program shim survived uninstall"
        assert not XvmClient.is_registered(PKG), "Program registration survived uninstall"
