"""Tests for the eget package."""
import io
import os
from pathlib import Path
import subprocess
import tarfile
import tempfile

import pytest

from tests.lib.xpkg_parser import parse_xpkg
from tests.lib.assertions import (
    assert_required_fields,
    assert_valid_spec,
    assert_valid_type,
    assert_no_typos,
    assert_valid_xvm_node_kinds,
    assert_no_exec_xvm,
    assert_no_bashrc_modification,
    assert_no_direct_path_modification,
    assert_uses_new_api,
    assert_no_direct_pkg_manager,
    assert_xim_add_succeeds,
    assert_install_succeeds,
    assert_uninstall_succeeds,
)
from tests.lib.platform_utils import skip_if_not, under_test, xlings_home
from tests.lib.xvm_client import XvmClient

PKG = "eget"
PKG_FILE = "pkgs/e/eget.lua"
VERSION = "1.3.4"


@pytest.fixture(autouse=True)
def clear_xlings_paths_from_other_homes(monkeypatch):
    home = os.path.realpath(xlings_home())
    for name in ("XLINGS_BIN", "XLINGS_SUBOS_LIB"):
        value = os.environ.get(name)
        if value:
            resolved = os.path.realpath(os.path.expanduser(value))
            if resolved != home and not resolved.startswith(home + os.sep):
                monkeypatch.delenv(name, raising=False)


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_required_fields(self, meta):
        assert_required_fields(meta)

    @pytest.mark.static
    def test_valid_spec(self, meta):
        assert_valid_spec(meta)
        assert meta.spec == "2"

    @pytest.mark.static
    def test_valid_type(self, meta):
        assert_valid_type(meta)

    @pytest.mark.static
    def test_no_typos(self):
        assert_no_typos(PKG_FILE)

    @pytest.mark.static
    def test_xvm_node_kinds(self, meta):
        assert_valid_xvm_node_kinds(meta)


class TestIndex:
    @pytest.mark.index
    def test_xim_add(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestIsolation:
    @pytest.mark.isolation
    def test_no_exec_xvm(self):
        assert_no_exec_xvm(PKG_FILE)

    @pytest.mark.isolation
    def test_no_bashrc(self):
        assert_no_bashrc_modification(PKG_FILE)

    @pytest.mark.isolation
    def test_no_path_modification(self):
        assert_no_direct_path_modification(PKG_FILE)

    @pytest.mark.isolation
    def test_new_api(self):
        assert_uses_new_api(PKG_FILE)

    @pytest.mark.isolation
    def test_no_direct_package_manager(self):
        assert_no_direct_pkg_manager(PKG_FILE)


def eget_shim():
    subos = os.environ.get("XLINGS_TEST_SUBOS", "current")
    suffix = ".exe" if os.name == "nt" else ""
    bin_dir = Path(xlings_home()) / "subos" / subos / "bin"
    return bin_dir / ("eget" + suffix)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install_and_uninstall(self):
        package = under_test(PKG)
        shim = eget_shim()
        assert_install_succeeds(package, timeout=180)
        assert shim.is_file(), f"Missing installed shim: {shim}"
        assert XvmClient.is_registered("eget")
        assert_uninstall_succeeds(package)
        assert not shim.exists(), f"Shim survived uninstall: {shim}"
        assert XvmClient.info("eget") is None


class TestVerify:
    def _run_eget(self, *args):
        home = xlings_home()
        env = {**os.environ, "HOME": home, "XLINGS_HOME": home}
        return subprocess.run(
            [str(eget_shim()), *(str(arg) for arg in args)],
            capture_output=True,
            text=True,
            encoding="utf-8",
            timeout=30,
            env=env,
        )

    def _ensure_installed(self):
        assert_install_succeeds(under_test(PKG), timeout=180)

    @pytest.mark.verify
    @skip_if_not("linux")
    def test_version(self):
        self._ensure_installed()
        result = self._run_eget("--version")
        assert result.returncode == 0, result.stdout + result.stderr
        assert f"eget version {VERSION}" in result.stdout + result.stderr

    @pytest.mark.verify
    @skip_if_not("linux")
    def test_extracts_selected_file_from_local_archive(self):
        self._ensure_installed()
        contents = b"eget local archive extraction works\n"
        with tempfile.TemporaryDirectory() as work:
            root = Path(work)
            archive = root / "sample.tar.gz"
            output = root / "out"
            output.mkdir()
            with tarfile.open(archive, "w:gz") as bundle:
                member = tarfile.TarInfo("selected.txt")
                member.size = len(contents)
                member.mode = 0o644
                bundle.addfile(member, io.BytesIO(contents))

            result = self._run_eget(
                "--file", "selected.txt", "--to", output, archive
            )
            assert result.returncode == 0, result.stdout + result.stderr
            assert (output / "selected.txt").read_bytes() == contents


