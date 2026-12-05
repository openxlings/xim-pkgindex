"""hub's managed Git dependency and offline GitHub URL operations."""
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile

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

PKG = "hub"
PKG_FILE = "pkgs/h/hub.lua"
VERSION = "2.14.2"
ROOT = Path(__file__).resolve().parents[2]
SUPPORTED = pytest.mark.skipif(
    sys.platform not in ("linux", "win32"),
    reason="No managed macOS Git dependency exists in the index",
)


def _run(args, **kwargs):
    result = subprocess.run(
        [str(arg) for arg in args], capture_output=True, text=True,
        encoding="utf-8", errors="replace", timeout=240, **kwargs,
    )
    output = result.stdout + result.stderr
    assert result.returncode == 0 and "[error]" not in output.lower(), output
    return result.stdout


def _xlings(*args):
    suffix = ".exe" if os.name == "nt" else ""
    binary = Path(xlings_home()) / "bin" / ("xlings" + suffix)
    command = str(binary) if binary.is_file() else shutil.which("xlings")
    assert command, "xlings is required for index/lifecycle checks"
    return _run([command, *args], cwd=tempfile.gettempdir())


def _shim(name=PKG):
    suffix = ".exe" if os.name == "nt" else ""
    subos = os.environ.get("XLINGS_TEST_SUBOS")
    for candidate in ([subos] if subos else ["current", "default"]):
        binary = Path(xlings_home()) / "subos" / candidate / "bin" / (name + suffix)
        if binary.is_file():
            return binary
    pytest.fail(f"Missing managed {name} shim")


class TestStatic:
    @pytest.mark.static
    def test_metadata(self):
        meta = parse_xpkg(PKG_FILE)
        for check in (assert_required_fields, assert_valid_spec, assert_valid_type,
                      assert_config_registers_package_name, assert_valid_xvm_node_kinds):
            check(meta)
        assert_no_typos(PKG_FILE)


class TestIsolation:
    @pytest.mark.isolation
    @pytest.mark.parametrize("check", [
        assert_no_exec_xvm, assert_no_bashrc_modification,
        assert_no_direct_path_modification, assert_no_direct_pkg_manager,
        assert_uses_new_api,
    ])
    def test_subos_boundaries(self, check):
        check(PKG_FILE)


class TestIndex:
    @pytest.mark.index
    def test_register_and_search(self):
        _xlings("config", "--add-xpkg", str(ROOT / PKG_FILE))
        local_index = Path(xlings_home()) / "data" / "xim-pkgindex-local"
        shutil.copytree(ROOT / "libs", local_index / "libs", dirs_exist_ok=True)
        assert re.search(r"\b(?:local|xim):hub\b", _xlings("search", PKG)), PKG


@SUPPORTED
class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        _xlings("install", under_test(PKG, version), "-y", "--agent")
        assert _shim().is_file() and _shim("git").is_file()
        assert PKG in _xlings("list", PKG, "--agent")


@SUPPORTED
class TestVerify:
    @pytest.mark.verify
    def test_version(self, tmp_path):
        expected = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        assert re.search(r"\bhub version " + re.escape(expected) + r"\b",
                         _run([_shim(), "--version"], cwd=tmp_path))

    @pytest.mark.verify
    def test_offline_repository_and_github_urls(self, tmp_path):
        git = _shim("git")
        hub = _shim()
        global_config = tmp_path / "empty.gitconfig"
        global_config.write_text("", encoding="utf-8")
        env = {key: value for key, value in os.environ.items()
               if not key.startswith(("GIT_", "GITHUB_", "HUB_"))}
        env.update({
            "GIT_CONFIG_NOSYSTEM": "1",
            "GIT_CONFIG_GLOBAL": str(global_config),
            "GIT_TERMINAL_PROMPT": "0",
            "HUB_CONFIG": str(tmp_path / "hub-config"),
            "GIT_AUTHOR_DATE": "2000-01-01T00:00:00+00:00",
            "GIT_COMMITTER_DATE": "2000-01-01T00:00:00+00:00",
            # hub's Git subprocess cannot fall back to a host installation.
            "PATH": str(git.parent),
        })
        repo = tmp_path / "repository"
        repo.mkdir()

        def run(binary, *args):
            return _run([binary, *args], cwd=repo, env=env)

        run(hub, "init", "--quiet", ".")
        (repo / "hello.txt").write_text("hello hub\n", encoding="utf-8")
        run(hub, "add", "hello.txt")
        run(hub, "-c", "user.name=Package Test", "-c", "user.email=test@example.invalid",
            "-c", "commit.gpgsign=false", "commit", "--quiet", "-m", "offline fixture")
        assert run(hub, "log", "-1", "--format=%s").strip() == "offline fixture"
        assert run(git, "status", "--porcelain").strip() == ""
        run(git, "remote", "add", "origin", "https://github.com/xlings-fixture/hub-fixture.git")
        assert run(hub, "browse", "--url", "xlings-fixture/hub-fixture").strip() == (
            "https://github.com/xlings-fixture/hub-fixture"
        )
        assert run(hub, "browse", "--url", "--", "issues").strip() == (
            "https://github.com/xlings-fixture/hub-fixture/issues"
        )
        assert not (tmp_path / "hub-config").exists(), "Offline commands must not request credentials"

    @pytest.mark.verify
    def test_payload_and_registration(self):
        version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        roots = list((Path(xlings_home()) / "data" / "xpkgs").glob(f"*-x-{PKG}/{version}"))
        assert len(roots) == 1, roots
        files = (["bin/hub.exe", "LICENSE.txt", "README.txt", "share/doc/hub-doc/hub.1.html"]
                 if os.name == "nt" else ["bin/hub", "LICENSE", "README.md", "share/man/man1/hub.1"])
        for name in files:
            assert (roots[0] / name).is_file(), name
        workspace = json.loads((_shim().parent.parent / ".xlings.json").read_text(encoding="utf-8"))["workspace"]
        assert PKG in workspace and "git" in workspace


@SUPPORTED
class TestUninstall:
    @pytest.mark.lifecycle
    def test_remove_and_cleanup(self):
        shim = _shim()
        _xlings("remove", under_test(PKG), "-y", "--agent")
        assert not shim.exists() and not shim.is_symlink(), f"Leftover shim: {shim}"
        for config in (Path(xlings_home()) / "subos").glob("*/.xlings.json"):
            workspace = json.loads(config.read_text(encoding="utf-8")).get("workspace") or {}
            assert PKG not in workspace, f"Leftover registration: {config}"
        assert not list((Path(xlings_home()) / "data" / "xpkgs").glob(f"*-x-{PKG}/*/bin/hub*"))
