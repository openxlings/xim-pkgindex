"""bit: isolated payload, managed Git runtime, and offline repository workflow."""
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

import pytest

from tests.lib.assertions import (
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

PKG = "bit"
PKG_FILE = "pkgs/b/bit.lua"
VERSION = "1.1.2"
ROOT = Path(__file__).resolve().parents[2]
SUPPORTED = pytest.mark.skipif(
    sys.platform not in ("linux", "win32"),
    reason="No indexed xim:git runtime exists for macOS",
)


def _home():
    value = os.environ.get("XLINGS_HOME")
    assert value, "XLINGS_HOME must point to a throwaway test home"
    home = Path(value).resolve()
    assert home != Path.home() / ".xlings", "refusing to use the developer's xlings home"
    return home


def _clean_env():
    keep = {"XLINGS_HOME", "XLINGS_TEST_SUBOS", "XLINGS_TEST_VERSION"}
    return {
        key: value for key, value in os.environ.items()
        if not key.startswith("XLINGS_") or key in keep
    }


def _xlings(*args):
    home = _home()
    name = "xlings.exe" if os.name == "nt" else "xlings"
    binary = home / "bin" / name
    command = str(binary) if binary.is_file() else shutil.which(name)
    assert command, "xlings dispatcher missing from the isolated test environment"
    result = subprocess.run(
        [command, *args], cwd=tempfile.gettempdir(), env=_clean_env(),
        capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=240,
    )
    output = result.stdout + result.stderr
    assert result.returncode == 0 and "[error]" not in output.lower(), output
    return output


def _target(version=""):
    return under_test(PKG, version, home=str(_home()))


def _subos_bin():
    home = _home()
    requested = os.environ.get("XLINGS_TEST_SUBOS")
    candidates = [requested] if requested else ["current", "default"]
    suffix = ".exe" if os.name == "nt" else ""
    for subos in candidates:
        directory = home / "subos" / subos / "bin"
        if (directory / ("bit" + suffix)).is_file():
            return directory
    pytest.fail("managed bit shim missing from the selected test SubOS")


def _payload():
    target = _target()
    namespace = target.split(":", 1)[0]
    version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
    name = "bit.exe" if os.name == "nt" else "bit"
    return _home() / "data" / "xpkgs" / f"{namespace}-x-{PKG}" / version / name


def _ensure_installed():
    version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
    _xlings("install", _target(version), "-y", "--agent")
    shim_dir = _subos_bin()
    suffix = ".exe" if os.name == "nt" else ""
    assert (shim_dir / ("git" + suffix)).is_file(), "xim:git runtime shim was not installed"
    assert _payload().is_file(), "bit payload is missing despite install success"
    return shim_dir


def _run(binary, *args, cwd, env, timeout=30):
    result = subprocess.run(
        [str(binary), *args], cwd=cwd, env=env, capture_output=True,
        text=True, encoding="utf-8", errors="replace", timeout=timeout,
    )
    output = result.stdout + result.stderr
    assert result.returncode == 0, f"{binary} {' '.join(args)} failed:\n{output}"
    return result.stdout


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_metadata(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_valid_xvm_node_kinds(meta)
        assert_no_typos(PKG_FILE)


class TestIsolation:
    @pytest.mark.isolation
    def test_subos_only(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)


class TestIndex:
    @pytest.mark.index
    def test_registration(self):
        _xlings("config", "--add-xpkg", str((ROOT / PKG_FILE).resolve()))
        assert PKG in _xlings("search", PKG, "--agent")


@SUPPORTED
class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install_registers_payload_and_git_dependency(self):
        shim_dir = _ensure_installed()
        suffix = ".exe" if os.name == "nt" else ""
        assert (shim_dir / ("bit" + suffix)).is_file()
        assert (shim_dir / ("git" + suffix)).is_file()
        assert _payload().is_file()
        assert PKG in _xlings("list", PKG, "--agent")

    @pytest.mark.lifecycle
    def test_uninstall_removes_payload_and_shim(self):
        shim_dir = _ensure_installed()
        suffix = ".exe" if os.name == "nt" else ""
        shim = shim_dir / ("bit" + suffix)
        _xlings("remove", _target(), "-y", "--agent")
        assert not shim.exists() and not shim.is_symlink(), f"Leftover shim: {shim}"
        assert not _payload().exists(), f"Leftover payload: {_payload()}"


@SUPPORTED
class TestVerify:
    @pytest.mark.verify
    def test_version(self):
        shim_dir = _ensure_installed()
        suffix = ".exe" if os.name == "nt" else ""
        output = _run(shim_dir / ("bit" + suffix), "--version",
                      cwd=tempfile.gettempdir(), env=_clean_env())
        version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        assert f"bit version {version}" in output
        assert "git version " in output

    @pytest.mark.verify
    def test_offline_git_add_and_commit(self, tmp_path):
        shim_dir = _ensure_installed()
        suffix = ".exe" if os.name == "nt" else ""
        bit = shim_dir / ("bit" + suffix)
        git = shim_dir / ("git" + suffix)
        config = tmp_path / "isolated.gitconfig"
        config.write_text("", encoding="utf-8")
        env = {key: value for key, value in os.environ.items() if not key.startswith("GIT_")}
        env = {key: value for key, value in env.items()
               if not key.startswith("XLINGS_") or key in {"XLINGS_HOME", "XLINGS_TEST_SUBOS"}}
        env.update({
            "XLINGS_HOME": str(_home()),
            "GIT_CONFIG_NOSYSTEM": "1",
            "GIT_CONFIG_GLOBAL": str(config),
            "GIT_TERMINAL_PROMPT": "0",
            "GIT_AUTHOR_NAME": "bit package test",
            "GIT_AUTHOR_EMAIL": "bit@example.invalid",
            "GIT_COMMITTER_NAME": "bit package test",
            "GIT_COMMITTER_EMAIL": "bit@example.invalid",
            "BIT_INTERACTIVE": "false",
            "NO_COLOR": "1",
            "PATH": str(shim_dir) + os.pathsep + os.environ.get("PATH", ""),
        })
        repo = tmp_path / "repository"
        repo.mkdir()
        _run(git, "init", "--quiet", "-b", "main", cwd=repo, env=env)
        content = "bit should operate on this offline repository\n"
        (repo / "sample.txt").write_text(content, encoding="utf-8")
        _run(bit, "add", "sample.txt", cwd=repo, env=env)
        output = _run(bit, "commit", "-m", "add offline fixture", cwd=repo, env=env)
        assert "add offline fixture" in output
        assert _run(git, "status", "--porcelain", cwd=repo, env=env).strip() == ""
        assert _run(git, "log", "-1", "--format=%s", cwd=repo, env=env).strip() == "add offline fixture"
        assert _run(git, "show", "HEAD:sample.txt", cwd=repo, env=env) == content
        assert config.read_text(encoding="utf-8") == ""
