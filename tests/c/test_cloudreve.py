"""Cloudreve package contracts and offline CLI acceptance (never start a server)."""
import base64
import os
from pathlib import Path
import re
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
    assert_xim_add_succeeds,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xlings_client import XlingsClient
from tests.lib.xpkg_parser import parse_xpkg
from tests.lib.xvm_client import XvmClient

PKG = "cloudreve"
PKG_FILE = "pkgs/c/cloudreve.lua"
VERSION = "4.19.1"


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    @pytest.mark.parametrize("check", [
        assert_required_fields, assert_valid_spec, assert_valid_type,
        assert_config_registers_package_name, assert_valid_xvm_node_kinds,
    ])
    def test_metadata(self, meta, check):
        check(meta)

    @pytest.mark.static
    def test_identity_and_platforms(self, meta):
        assert meta.name == PKG
        assert meta.spec == "2"
        assert meta.programs == [PKG]
        assert set(meta.platforms) == {"linux", "macosx", "windows"}
        assert meta.has_installed and meta.has_install and meta.has_uninstall
        assert_no_typos(PKG_FILE)


class TestIsolation:
    @pytest.mark.isolation
    @pytest.mark.parametrize("check", [
        assert_no_exec_xvm, assert_no_bashrc_modification,
        assert_no_direct_path_modification, assert_no_direct_pkg_manager,
        assert_uses_new_api,
    ])
    def test_isolation(self, check):
        check(PKG_FILE)

    @pytest.mark.isolation
    def test_portable_hook_api(self, meta):
        allowed_shared = {"xim.pkgindex.payload", "xim.pkgindex.shell"}
        assert all(name.startswith("xim.libxpkg.") or name in allowed_shared
                   for name in meta.imports)
        assert not re.search(r"\b(?:path\.|os\.host\(|os\.arch\(|raise\(|try\s*\{)",
                             meta.raw_content)


class TestIndex:
    @pytest.mark.index
    def test_register(self):
        assert_xim_add_succeeds(PKG_FILE)


@pytest.fixture(scope="module")
def installed_cloudreve():
    """Reinstall after the CI install job's uninstall; never use a host binary."""
    spec = under_test(PKG, VERSION)
    ok, output = XlingsClient.install(spec, timeout=180)
    assert ok, output
    home = Path(xlings_home())
    namespace = spec.split(":", 1)[0]
    root = home / "data" / "xpkgs" / f"{namespace}-x-{PKG}" / VERSION
    subos = os.environ.get("XLINGS_TEST_SUBOS")
    if not subos:
        subos = "current" if (home / "subos" / "current").exists() else "default"
    exe = "cloudreve.exe" if os.name == "nt" else "cloudreve"
    shim = home / "subos" / subos / "bin" / exe
    try:
        assert (root / exe).is_file(), f"missing payload: {root / exe}"
        assert shim.is_file(), f"missing subos shim: {shim}"
        yield root, shim
    finally:
        ok, output = XlingsClient.remove(spec)
        assert ok, output
        assert not shim.exists() and not shim.is_symlink(), f"leaked shim: {shim}"
        assert not root.exists(), f"leaked payload: {root}"


def run_cloudreve(shim, cwd, *args):
    result = subprocess.run(
        [str(shim), "--use-working-dir", *args], cwd=cwd,
        capture_output=True, text=True, encoding="utf-8", timeout=15,
    )
    assert result.returncode == 0, result.stdout + result.stderr
    return result.stdout.strip()


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_installed_payload(self, installed_cloudreve):
        root, _ = installed_cloudreve
        for name in ("LICENSE", "README.md", "README_zh-CN.md"):
            assert (root / name).is_file(), f"missing upstream asset: {name}"
        assert not (root / "data").exists(), "installation initialized server state"
        assert not (root / "conf.ini").exists()
        assert not (root / "cloudreve.db").exists()
        assert XvmClient.is_registered(PKG)


class TestVerify:
    @pytest.mark.verify
    def test_help_does_not_initialize_server(self, installed_cloudreve, tmp_path):
        _, shim = installed_cloudreve
        output = run_cloudreve(shim, tmp_path, "--help")
        assert "master-key" in output and "server" in output
        assert not list(tmp_path.iterdir())

    @pytest.mark.verify
    def test_generate_256_bit_key_stdout(self, installed_cloudreve, tmp_path):
        _, shim = installed_cloudreve
        first = run_cloudreve(shim, tmp_path, "master-key", "generate")
        second = run_cloudreve(shim, tmp_path, "master-key", "generate")
        assert len(base64.b64decode(first, validate=True)) == 32
        assert len(base64.b64decode(second, validate=True)) == 32
        assert first != second
        assert not list(tmp_path.iterdir())

    @pytest.mark.verify
    def test_generate_key_file(self, installed_cloudreve, tmp_path):
        _, shim = installed_cloudreve
        key = tmp_path / "master.key"
        run_cloudreve(shim, tmp_path, "master-key", "generate", "--output", str(key))
        assert len(base64.b64decode(key.read_bytes(), validate=True)) == 32
        if os.name != "nt":
            assert key.stat().st_mode & 0o777 == 0o600
        assert list(tmp_path.iterdir()) == [key]
