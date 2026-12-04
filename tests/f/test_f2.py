"""f2: isolated installation and safe offline batch renaming."""
import json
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
from tests.lib.platform_utils import under_test
from tests.lib.xpkg_parser import parse_xpkg

PKG = "f2"
PKG_FILE = "pkgs/f/f2.lua"
VERSION = "2.2.2"
ROOT = Path(__file__).resolve().parents[2]
SUPPORTED = pytest.mark.skipif(
    sys.platform not in {"linux", "darwin", "win32"}, reason="unsupported platform"
)


def _home():
    value = os.environ.get("XLINGS_HOME")
    assert value, "XLINGS_HOME must point to a throwaway test home"
    return Path(value).resolve()


def _clean_env():
    keep = {"XLINGS_HOME", "XLINGS_TEST_SUBOS", "XLINGS_TEST_VERSION"}
    return {
        key: value for key, value in os.environ.items()
        if not key.startswith("XLINGS_") or key in keep
    }


def _xlings(*args):
    name = "xlings.exe" if os.name == "nt" else "xlings"
    binary = _home() / "bin" / name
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


def _payload_dir():
    namespace = _target().split(":", 1)[0]
    version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
    return _home() / "data" / "xpkgs" / f"{namespace}-x-{PKG}" / version


def _binary_name():
    return "f2.exe" if os.name == "nt" else "f2"


def _ensure_installed():
    _xlings("install", _target(os.environ.get("XLINGS_TEST_VERSION", VERSION)), "-y", "--agent")
    requested = os.environ.get("XLINGS_TEST_SUBOS")
    for subos in [requested] if requested else ["current", "default"]:
        shim = _home() / "subos" / subos / "bin" / _binary_name()
        if shim.is_file():
            assert (_payload_dir() / _binary_name()).is_file(), "installed payload missing"
            return shim
    pytest.fail("managed f2 shim missing from the selected test SubOS")


@pytest.fixture(scope="module")
def binary():
    return _ensure_installed()


@pytest.fixture
def f2_env(tmp_path):
    env = _clean_env()
    env.pop("F2_DEFAULT_OPTS", None)
    for key in ("HOME", "USERPROFILE", "XDG_CONFIG_HOME", "XDG_CACHE_HOME", "XDG_DATA_HOME", "APPDATA", "LOCALAPPDATA"):
        directory = tmp_path / key.lower()
        directory.mkdir()
        env[key] = str(directory)
    return env


def _run(binary, *args, cwd, env):
    return subprocess.run(
        [str(binary), "--no-color", *args], cwd=cwd, env=env,
        capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=30,
    )


class TestStatic:
    @pytest.mark.static
    def test_metadata(self):
        meta = parse_xpkg(PKG_FILE)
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
        _xlings("config", "--add-xpkg", str(ROOT / PKG_FILE))
        assert PKG in _xlings("search", PKG, "--agent")


@SUPPORTED
class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install_registers_payload(self):
        assert _ensure_installed().is_file()
        for name in ("LICENCE", "README.md", "CHANGELOG.md", "scripts/completions/f2.bash"):
            assert (_payload_dir() / name).is_file(), name
        assert PKG in _xlings("list", PKG, "--agent")

    @pytest.mark.lifecycle
    def test_uninstall_removes_payload_and_shim(self):
        shim = _ensure_installed()
        directory = _payload_dir()
        _xlings("remove", _target(), "-y", "--agent")
        assert not shim.exists() and not shim.is_symlink(), f"Leftover shim: {shim}"
        assert not directory.exists(), f"Leftover payload: {directory}"


@SUPPORTED
class TestVerify:
    @pytest.mark.verify
    def test_version(self, binary, tmp_path, f2_env):
        result = _run(binary, "--version", cwd=tmp_path, env=f2_env)
        assert result.returncode == 0, result.stderr
        assert os.environ.get("XLINGS_TEST_VERSION", VERSION) in result.stdout

    @pytest.mark.verify
    def test_dry_run_then_rename_preserves_data(self, binary, tmp_path, f2_env):
        work = tmp_path / "rename"
        work.mkdir()
        originals = {"old one.txt": b"alpha\x00\n", "old-two.txt": b"beta\xff\n", "keep.txt": b"untouched\n"}
        for name, data in originals.items():
            (work / name).write_bytes(data)
        args = ("--json", "-f", "^old", "-r", "new")
        preview = _run(binary, *args, cwd=work, env=f2_env)
        assert preview.returncode == 0, preview.stderr
        changes = json.loads(preview.stdout)
        assert {(item["source"], item["target"], item["status"]) for item in changes} == {
            ("old one.txt", "new one.txt", "ok"), ("old-two.txt", "new-two.txt", "ok")
        }
        assert {p.name: p.read_bytes() for p in work.iterdir()} == originals
        executed = _run(binary, *args, "--exec", cwd=work, env=f2_env)
        assert executed.returncode == 0, executed.stderr
        assert {p.name: p.read_bytes() for p in work.iterdir()} == {
            "new one.txt": originals["old one.txt"], "new-two.txt": originals["old-two.txt"],
            "keep.txt": originals["keep.txt"],
        }

    @pytest.mark.verify
    def test_conflict_refuses_to_overwrite(self, binary, tmp_path, f2_env):
        work = tmp_path / "conflict"
        work.mkdir()
        originals = {"source.txt": b"source\n", "target.txt": b"valuable target\n"}
        for name, data in originals.items():
            (work / name).write_bytes(data)
        result = _run(
            binary, "--json", "-f", r"^source\.txt$", "-r", "target.txt", "--exec", cwd=work, env=f2_env,
        )
        assert result.returncode != 0
        assert "conflict" in result.stderr.lower()
        assert json.loads(result.stdout)[0]["status"] == "target_exists"
        assert {p.name: p.read_bytes() for p in work.iterdir()} == originals

    @pytest.mark.verify
    def test_invalid_pattern_does_not_change_files(self, binary, tmp_path, f2_env):
        work = tmp_path / "invalid"
        work.mkdir()
        source = work / "source.txt"
        source.write_bytes(b"preserve\n")
        result = _run(binary, "-f", "[", "-r", "broken", "--exec", cwd=work, env=f2_env)
        assert result.returncode != 0
        assert "regexp" in result.stderr.lower()
        assert {p.name: p.read_bytes() for p in work.iterdir()} == {"source.txt": b"preserve\n"}
