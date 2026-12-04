"""Staticcheck packaging, dependency routing and offline analysis acceptance."""
import os
from pathlib import Path
import platform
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

PKG = "staticcheck"
REPO = Path(__file__).resolve().parents[2]
PKG_FILE = REPO / "pkgs/s/staticcheck.lua"
VERSION = os.environ.get("XLINGS_TEST_VERSION", "2026.2.2")
SUPPORTED = platform.system() in {"Linux", "Windows"} and platform.machine().lower() in {
    "x86_64", "amd64",
}
requires_target = pytest.mark.skipif(not SUPPORTED, reason="requires Linux/Windows x86_64")


def _env():
    env = os.environ.copy()
    env["XLINGS_BIN"] = str(_bindir())
    env["XLINGS_SUBOS_LIB"] = str(_bindir().parent / "lib")
    return env


def _xlings(*args, timeout=180):
    binary = shutil.which("xlings")
    assert binary, "xlings is required for package acceptance"
    result = subprocess.run(
        [str(Path(binary).resolve()), *args], env=_env(),
        capture_output=True, text=True, encoding="utf-8", timeout=timeout,
    )
    output = result.stdout + result.stderr
    assert result.returncode == 0, output
    assert "failed:" not in output.lower(), output
    return output


def _bindir():
    home = Path(xlings_home())
    name = os.environ.get("XLINGS_TEST_SUBOS", "current")
    bindir = home / "subos" / name / "bin"
    if not bindir.is_dir() and name == "current":
        bindir = home / "subos/default/bin"
    return bindir


def _shim(name):
    shim = _bindir() / (name + (".exe" if os.name == "nt" else ""))
    assert shim.is_file(), f"missing dependency or program shim: {shim}"
    return shim


def _run(*args, cwd=None, env=None):
    result = subprocess.run(
        [str(_shim(PKG)), *args], cwd=cwd,
        env=_env() if env is None else env,
        capture_output=True, text=True, encoding="utf-8", timeout=60,
    )
    return result.returncode, result.stdout + result.stderr


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(str(PKG_FILE))


class TestStatic:
    @pytest.mark.static
    @pytest.mark.parametrize("check", [
        assert_required_fields, assert_valid_spec, assert_valid_type,
        assert_config_registers_package_name, assert_valid_xvm_node_kinds,
    ])
    def test_metadata(self, meta, check):
        check(meta)

    @pytest.mark.static
    def test_no_typos(self):
        assert_no_typos(str(PKG_FILE))


class TestIsolation:
    @pytest.mark.isolation
    @pytest.mark.parametrize("check", [
        assert_no_exec_xvm, assert_no_bashrc_modification,
        assert_no_direct_path_modification, assert_uses_new_api,
        assert_no_direct_pkg_manager,
    ])
    def test_isolation(self, check):
        check(str(PKG_FILE))


class TestIndex:
    @pytest.mark.index
    def test_register_and_search(self):
        _xlings("config", "--add-xpkg", str(PKG_FILE))
        output = _xlings("search", PKG)
        assert PKG in output, output


class TestLifecycle:
    @pytest.mark.lifecycle
    @requires_target
    def test_install_real_payload_and_dependency(self):
        _xlings("install", under_test(PKG, VERSION), "-y", timeout=300)
        _shim(PKG)
        _shim("go")
        roots = list((Path(xlings_home()) / "data/xpkgs").glob(f"*-x-{PKG}/{VERSION}"))
        assert len(roots) == 1, roots
        executable = PKG + (".exe" if os.name == "nt" else "")
        for name in (executable, "LICENSE", "LICENSE-THIRD-PARTY"):
            assert (roots[0] / name).is_file(), f"missing installed payload: {name}"


class TestVerify:
    @pytest.mark.verify
    @requires_target
    def test_version(self):
        code, output = _run("-version")
        assert code == 0, output
        assert VERSION in output, output

    @pytest.mark.verify
    @requires_target
    def test_offline_go_analysis_uses_declared_dependency(self, tmp_path):
        # No host Go or network access can mask a broken dependency declaration.
        env = _env()
        env.update({
            "PATH": str(_bindir()), "GOENV": "off", "GOWORK": "off",
            "GOTOOLCHAIN": "local", "GOPROXY": "off", "GOSUMDB": "off",
            "GOCACHE": str(tmp_path / "go-cache"),
            "GOMODCACHE": str(tmp_path / "go-mod-cache"),
            "STATICCHECK_CACHE": str(tmp_path / "staticcheck-cache"),
            "CGO_ENABLED": "0",
        })
        # An inherited host GOROOT must not override the packaged toolchain.
        env.pop("GOROOT", None)
        env.pop("GOFLAGS", None)
        go = subprocess.run(
            [str(_shim("go")), "version"], env=env,
            capture_output=True, text=True, encoding="utf-8", timeout=30,
        )
        assert go.returncode == 0, go.stdout + go.stderr
        (tmp_path / "go.mod").write_text("module example.invalid/staticcheck-test\n\ngo 1.27.0\n", encoding="utf-8")
        source = tmp_path / "main.go"
        source.write_text("package main\nfunc main() { x := 1; x = x; _ = x }\n", encoding="utf-8")
        code, output = _run("-checks=SA4018", "./...", cwd=tmp_path, env=env)
        assert code == 1, output
        assert "SA4018" in output and "self-assignment" in output, output
        source.write_text("package main\nfunc main() {}\n", encoding="utf-8")
        code, output = _run("-checks=SA4018", "./...", cwd=tmp_path, env=env)
        assert code == 0, output
        assert not output.strip(), output
