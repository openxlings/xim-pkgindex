"""MediaMTX portable payload and offline CLI verification."""
import os
from pathlib import Path
import re
import subprocess

import pytest

from tests.lib.assertions import (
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
    assert_xvm_registered,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "mediamtx"
PKG_FILE = "pkgs/m/mediamtx.lua"
VERSION = "1.22.0"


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

    @pytest.mark.static
    def test_valid_type(self, meta):
        assert_valid_type(meta)

    @pytest.mark.static
    def test_no_typos(self):
        assert_no_typos(PKG_FILE)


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
    def test_no_host_package_manager(self):
        assert_no_direct_pkg_manager(PKG_FILE)

    @pytest.mark.isolation
    def test_portable_hooks(self):
        source = Path(PKG_FILE).read_text(encoding="utf-8")
        assert set(re.findall(r'import\("([^"]+)"\)', source)) <= {
            "xim.libxpkg.pkginfo",
            "xim.libxpkg.xvm",
            "xim.libxpkg.fs",
            "xim.pkgindex.payload",
        }
        assert not re.search(r'\b(?:path\.|is_host\(|os\.host\(|raise\()', source)


class TestIndex:
    @pytest.mark.index
    def test_xim_add(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test(PKG), timeout=180)


@pytest.fixture(scope="module")
def installed_root():
    version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
    roots = list((Path(xlings_home()) / "data" / "xpkgs").glob(f"*-x-{PKG}/{version}"))
    assert len(roots) == 1, f"Expected one installed {PKG}@{version}, found {roots}"
    return roots[0]


@pytest.fixture(scope="module")
def run_mediamtx():
    base = Path(xlings_home()) / "subos"
    subos = os.environ.get("XLINGS_TEST_SUBOS", "current")
    bindir = base / subos / "bin"
    if not bindir.is_dir():
        bindir = base / "default" / "bin"
    shim = bindir / ("mediamtx.exe" if os.name == "nt" else "mediamtx")
    assert shim.is_file(), f"Missing MediaMTX shim: {shim}"

    def run(*args, check=True, cwd=None):
        result = subprocess.run(
            [str(shim), *map(str, args)], capture_output=True, text=True,
            encoding="utf-8", timeout=30, cwd=cwd,
        )
        if check:
            assert result.returncode == 0, result.stdout + result.stderr
        return result

    return run


class TestVerify:
    @pytest.mark.verify
    def test_version(self, run_mediamtx):
        expected = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        assert run_mediamtx("--version").stdout.strip() == "v" + expected

    @pytest.mark.verify
    def test_help(self, run_mediamtx):
        result = run_mediamtx("--help")
        assert "--validate-conf" in result.stdout + result.stderr

    @pytest.mark.verify
    def test_xvm_registered(self):
        assert_xvm_registered(PKG)

    @pytest.mark.verify
    def test_payload_and_bundled_config(self, run_mediamtx, installed_root, tmp_path):
        executable = "mediamtx.exe" if os.name == "nt" else "mediamtx"
        for name in (executable, "LICENSE", "mediamtx.yml"):
            assert (installed_root / name).is_file(), f"Missing payload: {name}"
        config = installed_root / "mediamtx.yml"
        before = config.read_bytes()
        result = run_mediamtx("--validate-conf", config, cwd=tmp_path)
        assert "configuration file is valid" in result.stdout + result.stderr
        assert config.read_bytes() == before
        assert not list(tmp_path.iterdir()), "Offline validation must not create user configuration"

    @pytest.mark.verify
    def test_rejects_invalid_config_offline(self, run_mediamtx, tmp_path):
        config = tmp_path / "invalid.yml"
        config.write_text("unknownMediaMtxField: true\n", encoding="utf-8")
        result = run_mediamtx("--validate-conf", config, check=False, cwd=tmp_path)
        assert result.returncode != 0
        assert 'unknown field "unknownMediaMtxField"' in result.stdout + result.stderr
