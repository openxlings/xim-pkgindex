"""Official ls-lint resources, isolated lifecycle, and offline filename linting."""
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

PKG = "ls-lint"
PKG_FILE = "pkgs/l/ls-lint.lua"
ROOT = Path(__file__).resolve().parents[2]
VERSION = "2.3.2"


def run_xlings(*args):
    assert os.environ.get("XLINGS_HOME"), "Set an explicit isolated XLINGS_HOME"
    suffix = ".exe" if os.name == "nt" else ""
    binary = Path(xlings_home()) / "bin" / ("xlings" + suffix)
    command = str(binary) if binary.is_file() else shutil.which("xlings")
    assert command, "xlings is required for index and lifecycle checks"
    result = subprocess.run([command, *args], capture_output=True, text=True,
                            encoding="utf-8", errors="replace", timeout=180)
    output = result.stdout + result.stderr
    assert result.returncode == 0 and "[error]" not in output.lower(), output
    return output


def shim_path():
    assert os.environ.get("XLINGS_HOME"), "Set an explicit isolated XLINGS_HOME"
    suffix = ".exe" if os.name == "nt" else ""
    base = Path(xlings_home()) / "subos"
    subos = os.environ.get("XLINGS_TEST_SUBOS")
    for name in ([subos] if subos else ["current", "default"]):
        directory = base / name / "bin"
        if directory.is_dir():
            return directory / (PKG + suffix)
    pytest.fail("Missing active subos bin directory")


def assert_filename_lint(tmp_path):
    project = tmp_path / "project"
    project.mkdir(exist_ok=True)
    config = project / ".ls-lint.yml"
    config.write_text("ls:\n  .txt: kebab-case\n", encoding="utf-8")
    (project / "good-name.txt").write_text("valid filename\n", encoding="utf-8")
    command = [str(shim_path()), "--config", str(config),
               "--workdir", str(project), "--error-output-format", "json"]
    good = subprocess.run(command, cwd=tmp_path, capture_output=True, text=True, timeout=15)
    assert good.returncode == 0, good.stdout + good.stderr
    assert not good.stdout and not good.stderr
    invalid = project / "BadName.txt"
    invalid.write_text("invalid filename\n", encoding="utf-8")
    try:
        bad = subprocess.run(command, cwd=tmp_path, capture_output=True, text=True, timeout=15)
        assert bad.returncode == 1, bad.stdout + bad.stderr
        diagnostics = json.loads(bad.stderr)
        assert set(diagnostics) == {"BadName.txt"}, diagnostics
        assert diagnostics["BadName.txt"][".txt"] == ["kebabcase"]
        assert not bad.stdout
    finally:
        invalid.unlink()


class TestStatic:
    @pytest.mark.static
    def test_metadata(self):
        meta = parse_xpkg(PKG_FILE)
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_valid_xvm_node_kinds(meta)
        assert_config_registers_package_name(meta)
        assert_no_typos(PKG_FILE)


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
        run_xlings("config", "--add-xpkg", str(ROOT / PKG_FILE))
        assert PKG in run_xlings("search", under_test(PKG), "--agent")


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install_reinstall_and_uninstall(self, tmp_path):
        target = under_test(PKG, os.environ.get("XLINGS_TEST_VERSION", VERSION))
        run_xlings("install", target, "-y")
        shim = shim_path()
        assert shim.is_file()
        exe = "ls-lint.exe" if os.name == "nt" else "ls-lint"
        payloads = [p for p in (Path(xlings_home()) / "data" / "xpkgs").glob("*-x-ls-lint/*")
                    if (p / exe).is_file()]
        assert payloads, "Install must produce an executable, not just a shim"
        assert all((p / "LICENSE").is_file() for p in payloads)
        assert_filename_lint(tmp_path)
        assert PKG in run_xlings("list", "--agent")
        run_xlings("install", target, "-y")
        assert_filename_lint(tmp_path)
        run_xlings("remove", target, "-y")
        assert not shim.exists() and not shim.is_symlink()
        assert all(not p.exists() for p in payloads)
        registry = json.loads((shim.parent.parent / ".xlings.json").read_text(encoding="utf-8"))
        assert not (registry.get("workspace") or {}).get(PKG)
        run_xlings("install", target, "-y")
        assert_filename_lint(tmp_path)


class TestVerify:
    @pytest.mark.verify
    def test_version_and_filename_lint(self, tmp_path):
        result = subprocess.run([str(shim_path()), "--version"], capture_output=True,
                                text=True, timeout=15)
        assert result.returncode == 0, result.stdout + result.stderr
        version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        assert f"ls-lint v{version}" in result.stdout
        assert_filename_lint(tmp_path)
