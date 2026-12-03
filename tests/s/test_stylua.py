"""Verify official StyLua archives and real Lua-formatting behavior."""
import os
from pathlib import Path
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
    assert_xvm_registered,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg
from tests.lib.xvm_client import XvmClient

PKG = "stylua"
PKG_FILE = "pkgs/s/stylua.lua"
ROOT = Path(__file__).resolve().parents[2]
VERSION = "2.6.0"
FORMATTED = 'local function greet(name)\n\tprint("hello, " .. name)\nend\n'
UNFORMATTED = 'local function greet(name)\nprint("hello, "..name)\nend\n'
ASSET_HASHES = {
    "linux-x86_64-musl": "48ee7db28346f96f4bd545e190ab080a88a7b5a664e97649cf5d5c60426f402d",
    "linux-aarch64-musl": "278495597e3827417f3af7b9ad38011ad4a5ec725503553160ab69b7301059bb",
    "macos-x86_64": "90779aa873837b2dff8eb3361bd27950303914c24265a59cae0a0d0629d71585",
    "macos-aarch64": "dab9b66d340ca5ffc8225211f1dcf89b84783e09b8cbec8c518497eba81f3c42",
    "windows-x86_64": "fd13b4014e3b779c244bbc03f2c282e357f15bc526de6a6fa5ecbc447538313c",
}


def _xlings(*args):
    suffix = ".exe" if os.name == "nt" else ""
    native = Path(xlings_home()) / "bin" / ("xlings" + suffix)
    command = str(native) if native.is_file() else shutil.which("xlings")
    assert command, "xlings is required for index and lifecycle checks"
    result = subprocess.run(
        [command, *args, "--agent"], capture_output=True, text=True,
        encoding="utf-8", errors="replace", timeout=240,
    )
    output = result.stdout + result.stderr
    assert result.returncode == 0 and "[error]" not in output.lower(), output
    return output

def _repair_shims():
    suffix = ".exe" if os.name == "nt" else ""
    native = Path(xlings_home()) / "bin" / ("xlings" + suffix)
    command = str(native) if native.is_file() else shutil.which("xlings")
    assert command, "xlings is required for shim repair"
    subprocess.run(
        [command, "self", "doctor", "--fix", "--agent"],
        capture_output=True, text=True, encoding="utf-8", errors="replace",
        timeout=120,
    )



def _shim():
    suffix = ".exe" if os.name == "nt" else ""
    return Path(xlings_home()) / "subos" / "current" / "bin" / (PKG + suffix)


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_metadata_and_resource_matrix(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert meta.spec == "2"
        assert_valid_type(meta)
        assert_no_typos(PKG_FILE)
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)
        assert meta.programs == [PKG]
        assert set(meta.platforms) == {"linux", "macosx", "windows"}
        source = (ROOT / PKG_FILE).read_text(encoding="utf-8")
        assert '"latest"] = { ref = "2.6.0" }' in source
        for asset, digest in ASSET_HASHES.items():
            assert digest in source, f"missing verified release digest for {asset}"
        assert 'windows = {\n                        x86_64 =' in source
        assert "aarch64" not in source.split("windows = {", 1)[1].split("},", 1)[0]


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
        _xlings("config", "--add-xpkg", str(ROOT / PKG_FILE))
        assert PKG in _xlings("search", PKG)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        _xlings("install", under_test(PKG, version), "--yes")
        _repair_shims()
        assert _shim().is_file(), "install must create a working StyLua shim"
        suffix = ".exe" if os.name == "nt" else ""
        payloads = list((Path(xlings_home()) / "data" / "xpkgs").glob(
            f"*-x-{PKG}/{version}/stylua{suffix}"
        ))
        assert payloads and all(path.is_file() for path in payloads)
        if os.name != "nt":
            assert all(os.access(path, os.X_OK) for path in payloads)



@pytest.fixture
def program():
    _repair_shims()
    shim = _shim()
    assert shim.is_file(), f"Missing StyLua shim: {shim}"
    return str(shim)


class TestVerify:
    @pytest.mark.verify
    def test_version_and_registration(self, program):
        result = subprocess.run(
            [program, "--version"], capture_output=True, text=True, timeout=30,
        )
        assert result.returncode == 0, result.stdout + result.stderr
        assert result.stdout.strip() == f"stylua {VERSION}"
        assert_xvm_registered(PKG)

    @pytest.mark.verify
    def test_formats_lua_and_checks_input(self, program, tmp_path):
        source = tmp_path / "sample.lua"
        source.write_text(UNFORMATTED, encoding="utf-8")
        formatted = subprocess.run(
            [program, str(source)], cwd=tmp_path, capture_output=True,
            text=True, timeout=30,
        )
        assert formatted.returncode == 0, formatted.stdout + formatted.stderr
        assert source.read_text(encoding="utf-8") == FORMATTED

        clean = subprocess.run(
            [program, "--check", str(source)], cwd=tmp_path,
            capture_output=True, text=True, timeout=30,
        )
        assert clean.returncode == 0, clean.stdout + clean.stderr

        source.write_text(UNFORMATTED, encoding="utf-8")
        dirty = subprocess.run(
            [program, "--check", str(source)], cwd=tmp_path,
            capture_output=True, text=True, timeout=30,
        )
        assert dirty.returncode != 0
        assert source.read_text(encoding="utf-8") == UNFORMATTED
        assert set(tmp_path.iterdir()) == {source}
    @pytest.mark.lifecycle
    def test_remove(self):
        _xlings("remove", under_test(PKG), "--yes")
        shim = _shim()
        assert not shim.exists() and not shim.is_symlink(), "program shim survived uninstall"
        assert not XvmClient.is_registered(PKG), "program registration survived uninstall"
