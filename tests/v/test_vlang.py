"""V compiler package: isolated lifecycle and real native compilation."""
import json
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
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "vlang"
PKG_FILE = "pkgs/v/vlang.lua"
ROOT = Path(__file__).resolve().parents[2]
VERSION = "0.5.2"
BUNDLED = (
    "v.mod", "vlib/builtin/builtin.v", "cmd/v/v.v",
    "thirdparty/tcc/tcc.exe", "thirdparty/tcc/lib/libgc.a",
)


def _env():
    assert os.environ.get("XLINGS_HOME"), "Set a throwaway XLINGS_HOME for integration tests"
    env = {key: value for key, value in os.environ.items()
           if not key.startswith("XLINGS_") or key in (
               "XLINGS_HOME", "XLINGS_TEST_VERSION", "XLINGS_TEST_SUBOS",
           )}
    home = Path(xlings_home()).resolve()
    subos = os.environ.get("XLINGS_TEST_SUBOS", "default")
    root = home / "subos" / subos
    assert root.resolve().is_relative_to(home)
    env.update({
        "XLINGS_ACTIVE_SUBOS": subos,
        "XLINGS_BIN": str(root / "bin"),
        "XLINGS_SUBOS_LIB": str(root / "lib"),
        "XLINGS_SUBOS_LIBS": str(root / "lib"),
    })
    return env


def _xlings(*args):
    env = _env()
    suffix = ".exe" if os.name == "nt" else ""
    executable = Path(xlings_home()) / "bin" / ("xlings" + suffix)
    if not executable.is_file():
        executable = shutil.which("xlings")
    assert executable, "Native xlings executable required"
    if args and args[0] in ("install", "remove"):
        args = (*args, "--subos", env["XLINGS_ACTIVE_SUBOS"])
    result = subprocess.run(
        [str(executable), *args], env=env, capture_output=True, text=True, timeout=180,
    )
    assert result.returncode == 0, result.stdout + result.stderr
    assert "[error]" not in result.stdout + result.stderr, result.stdout + result.stderr
    return result.stdout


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
    def test_no_host_mutation(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)


class TestIndex:
    @pytest.mark.index
    def test_register_and_search(self):
        _env()
        shutil.copytree(
            ROOT / "libs", Path(xlings_home()) / "data" / "xim-pkgindex-local" / "libs",
            dirs_exist_ok=True,
        )
        _xlings("config", "--add-xpkg", str(ROOT / PKG_FILE))
        assert PKG in _xlings("search", under_test(PKG), "--agent")


@pytest.fixture(scope="module")
def installed_vlang():
    env = _env()
    shutil.copytree(
        ROOT / "libs", Path(xlings_home()) / "data" / "xim-pkgindex-local" / "libs",
        dirs_exist_ok=True,
    )
    version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
    target = under_test(PKG, version)
    home = Path(xlings_home())
    subos = home / "subos" / env["XLINGS_ACTIVE_SUBOS"]
    suffix = ".exe" if os.name == "nt" else ""
    shim = subos / "bin" / ("v" + suffix)
    namespace = under_test(PKG).split(":", 1)[0]
    directory = home / "data" / "xpkgs" / f"{namespace}-x-{PKG}" / version
    _xlings("install", target, "--yes", "--agent")
    try:
        assert shim.is_file(), f"Missing compiler route: {shim}"
        assert (directory / ("v" + suffix)).is_file()
        for asset in BUNDLED:
            assert (directory / asset).is_file(), f"Missing bundled runtime: {asset}"
        yield shim, directory
    finally:
        _xlings("remove", target, "--yes", "--agent")
        assert not shim.exists() and not shim.is_symlink(), "Uninstall left the v route"
        assert not directory.exists(), "Uninstall left the V payload"
        registry = json.loads((subos / ".xlings.json").read_text(encoding="utf-8"))
        assert not (registry.get("workspace") or {}).get("v"), "Uninstall left the v node"
        assert not (registry.get("workspace") or {}).get(PKG), "Uninstall left the package group"


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_compiler_version(self, installed_vlang):
        shim, _ = installed_vlang
        result = subprocess.run(
            [str(shim), "version"], env=_env(), capture_output=True, text=True, timeout=30,
        )
        assert result.returncode == 0, result.stdout + result.stderr
        assert f"V {os.environ.get('XLINGS_TEST_VERSION', VERSION)}" in result.stdout


class TestVerify:
    @pytest.mark.verify
    def test_compile_and_run(self, installed_vlang, tmp_path):
        shim, _ = installed_vlang
        source = tmp_path / "hello.v"
        source.write_text("import strings\nfn main() { println(strings.repeat(`v`, 3)) }\n", encoding="utf-8")
        binary = tmp_path / ("hello.exe" if os.name == "nt" else "hello")
        result = subprocess.run(
            [str(shim), "-o", str(binary), str(source)], cwd=tmp_path,
            env=_env(), capture_output=True, text=True, timeout=60,
        )
        assert result.returncode == 0, result.stdout + result.stderr
        result = subprocess.run(
            [str(binary)], cwd=tmp_path, env=_env(), capture_output=True, text=True, timeout=30,
        )
        assert result.returncode == 0, result.stdout + result.stderr
        assert result.stdout.strip() == "vvv"
