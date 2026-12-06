"""Standalone interactsh client checks; never register callbacks or scan targets."""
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
from tests.lib.platform_utils import under_test, xlings_home, xpkgs_dir
from tests.lib.xpkg_parser import parse_xpkg

PKG = "interactsh-client"
PKG_FILE = "pkgs/i/interactsh-client.lua"
VERSION = "1.4.1"


class TestStatic:
    @pytest.mark.static
    def test_metadata(self):
        meta = parse_xpkg(PKG_FILE)
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)
        assert_no_typos(PKG_FILE)


class TestIsolation:
    @pytest.mark.isolation
    def test_isolation(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)


class TestIndex:
    @pytest.mark.index
    def test_register(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test(PKG))


def _run(tmp_path, *args):
    root = Path(xlings_home()) / "subos"
    scope = os.environ.get("XLINGS_TEST_SUBOS", "current")
    bindir = root / scope / "bin"
    if not bindir.is_dir():
        bindir = root / "default" / "bin"
    exe = bindir / (PKG + (".exe" if os.name == "nt" else ""))
    assert exe.is_file(), f"Missing installed shim: {exe}"
    env = os.environ.copy()
    env.update({
        "HOME": str(tmp_path),
        "USERPROFILE": str(tmp_path),
        "HOMEDRIVE": tmp_path.drive,
        "HOMEPATH": str(tmp_path)[len(tmp_path.drive):],
        "XDG_CONFIG_HOME": str(tmp_path / "config"),
        "XDG_CACHE_HOME": str(tmp_path / "cache"),
    })
    # -duc prevents update requests; only early-exit flags/validation are used.
    return subprocess.run(
        [str(exe), "-duc", *args], env=env, cwd=tmp_path,
        stdin=subprocess.DEVNULL, capture_output=True, text=True,
        encoding="utf-8", errors="replace", timeout=20,
    )


class TestVerify:
    @pytest.mark.verify
    def test_version(self, tmp_path):
        result = _run(tmp_path, "-version")
        output = result.stdout + result.stderr
        assert result.returncode == 0, output
        assert "Current Version: " + os.environ.get("XLINGS_TEST_VERSION", VERSION) in output

    @pytest.mark.verify
    def test_client_help(self, tmp_path):
        result = _run(tmp_path, "-help")
        output = result.stdout + result.stderr
        assert result.returncode == 0, output
        assert "Interactsh client" in output
        for option in ("-server", "-poll-interval", "-session-file", "-disable-update-check"):
            assert option in output

    @pytest.mark.verify
    @pytest.mark.parametrize("flag,field", [
        ("-cidl", "CorrelationIdLength"),
        ("-cidn", "CorrelationIdNonceLength"),
    ])
    def test_rejects_unsafe_correlation_lengths(self, tmp_path, flag, field):
        # Upstream validates these before constructing its HTTP client or RSA
        # keys: no default/external server registration, DNS, or polling.
        result = _run(tmp_path, flag, "1")
        output = result.stdout + result.stderr
        assert result.returncode != 0, output
        assert field + " must be at least" in output
        assert "Listing" not in output

    @pytest.mark.verify
    def test_payload(self):
        version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        roots = list(Path(xpkgs_dir()).glob(f"*-x-{PKG}/{version}"))
        assert len(roots) == 1, roots
        root = roots[0]
        exe = PKG + (".exe" if os.name == "nt" else "")
        for name in (exe, "LICENSE.md", "README.md"):
            assert (root / name).is_file(), name
        assert not (root / "interactsh-server").exists()
        assert not (root / "interactsh-server.exe").exists()

    @pytest.mark.verify
    def test_xvm_registered(self):
        assert_xvm_registered(PKG)
