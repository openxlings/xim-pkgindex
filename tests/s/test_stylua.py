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
from tests.lib.xlings_client import place_client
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
    result = subprocess.run(
        [command, "self", "doctor", "--fix", "--agent"],
        capture_output=True, text=True, encoding="utf-8", errors="replace",
        timeout=120,
    )
    output = result.stdout + result.stderr
    assert result.returncode == 0 and "[error]" not in output.lower(), output


def _shim():
    suffix = ".exe" if os.name == "nt" else ""
    subos = os.environ.get("XLINGS_TEST_SUBOS", "current")
    return Path(xlings_home()) / "subos" / subos / "bin" / (PKG + suffix)


@pytest.fixture(scope="module")
def isolated_xlings(tmp_path_factory):
    suffix = ".exe" if os.name == "nt" else ""
    native = Path(xlings_home()) / "bin" / ("xlings" + suffix)
    source = str(native) if native.is_file() else shutil.which("xlings")
    if not source:
        pytest.skip("xlings is required for index and lifecycle checks")

    work = tmp_path_factory.mktemp("stylua")
    home = work / "xlings home with 'quote"
    user_home = work / "user home with 'quote"
    user_home.mkdir()
    manager = home / "bin" / ("xlings" + suffix)
    manager.parent.mkdir(parents=True)
    place_client(home)

    env = {
        key: value for key, value in os.environ.items()
        if not key.startswith(("XLINGS_", "XVM_", "XIM_")) or key == "XLINGS_TEST_VERSION"
    }
    old_home = Path(os.environ.get("XLINGS_HOME", Path.home() / ".xlings")).resolve()
    search_path = [
        entry for entry in env.get("PATH", "").split(os.pathsep)
        if entry and not Path(entry).resolve().is_relative_to(old_home)
    ]
    env.update({
        "XLINGS_HOME": str(home),
        "XLINGS_TEST_SUBOS": "default",
        "HOME": str(user_home),
        "USERPROFILE": str(user_home),
        "XDG_CONFIG_HOME": str(work / "config"),
        "XDG_DATA_HOME": str(work / "data"),
        "XDG_CACHE_HOME": str(work / "cache"),
        "APPDATA": str(work / "roaming"),
        "LOCALAPPDATA": str(work / "local"),
        "PATH": os.pathsep.join([str(manager.parent), *search_path]),
    })

    patch = pytest.MonkeyPatch()
    try:
        for key in tuple(os.environ):
            if key.startswith(("XLINGS_", "XVM_", "XIM_")) and key != "XLINGS_TEST_VERSION":
                patch.delenv(key, raising=False)
        for key in ("XLINGS_HOME", "XLINGS_TEST_SUBOS", "HOME", "USERPROFILE",
                    "XDG_CONFIG_HOME", "XDG_DATA_HOME", "XDG_CACHE_HOME",
                    "APPDATA", "LOCALAPPDATA", "PATH"):
            patch.setenv(key, env[key])

        _xlings("self", "init", "--home", str(home))
        _xlings("config", "--add-xpkg", str(ROOT / PKG_FILE))
        shutil.copytree(ROOT / "libs", home / "data" / "xim-pkgindex-local" / "libs",
                        dirs_exist_ok=True)
        yield home
    finally:
        patch.undo()


@pytest.fixture(scope="module")
def installed_stylua(isolated_xlings):
    version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
    target = under_test(PKG, version)
    suffix = ".exe" if os.name == "nt" else ""
    package_root = Path(xlings_home()) / "data" / "xpkgs"
    try:
        _xlings("install", target, "--yes")
        _repair_shims()
        shim = _shim()
        assert shim.is_file(), "install must create a working StyLua shim"
        payloads = list(package_root.glob(f"*-x-{PKG}/{version}/stylua{suffix}"))
        assert payloads and all(path.is_file() for path in payloads)
        if os.name != "nt":
            assert all(os.access(path, os.X_OK) for path in payloads)
        yield shim
    finally:
        if any((package_root / f"{namespace}-x-{PKG}" / version).exists()
               for namespace in ("local", "xim")):
            _xlings("remove", target, "--yes")


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


@pytest.fixture
def program(installed_stylua):
    return str(installed_stylua)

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
    def test_register_and_search(self, isolated_xlings):
        assert PKG in _xlings("search", PKG)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self, installed_stylua):
        assert installed_stylua.is_file(), "install must create a working StyLua shim"



class TestVerify:
    @pytest.mark.verify
    def test_version_and_registration(self, program):
        result = subprocess.run(
            [program, "--version"], capture_output=True, text=True, timeout=30,
        )
        assert result.returncode == 0, result.stdout + result.stderr
        expected_version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        assert result.stdout.strip() == f"stylua {expected_version}"
        assert_xvm_registered(PKG)

    @pytest.mark.verify
    def test_formats_lua_and_checks_input(self, program, tmp_path):
        source_dir = tmp_path / "space and 'quote"
        source_dir.mkdir()
        source = source_dir / "sample.lua"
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
        assert set(tmp_path.rglob("*")) == {source_dir, source}
    @pytest.mark.lifecycle
    def test_remove(self, installed_stylua):
        version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        _xlings("remove", under_test(PKG), "--yes")
        shim = _shim()
        assert not shim.exists() and not shim.is_symlink(), "program shim survived uninstall"
        assert not XvmClient.is_registered(PKG), "program registration survived uninstall"
        payload_dirs = list((Path(xlings_home()) / "data" / "xpkgs").glob(
            f"*-x-{PKG}/{version}"
        ))
        assert not any(path.exists() for path in payload_dirs), "package payload survived uninstall"
