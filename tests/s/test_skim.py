"""Official skim payload, isolated sk routing, and deterministic selection."""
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
    assert_required_fields,
    assert_uses_new_api,
    assert_valid_spec,
    assert_valid_type,
    assert_valid_xvm_node_kinds,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

ROOT = Path(__file__).resolve().parents[2]
PKG_FILE = "pkgs/s/skim.lua"
VERSION = "5.9.0"


def xlings(*args):
    suffix = ".exe" if os.name == "nt" else ""
    binary = Path(xlings_home()) / "bin" / ("xlings" + suffix)
    command = str(binary) if binary.is_file() else shutil.which("xlings")
    assert command, "xlings is required"
    result = subprocess.run([command, *args], capture_output=True, text=True,
                            encoding="utf-8", errors="replace", timeout=180)
    output = result.stdout + result.stderr
    assert result.returncode == 0 and "[error]" not in output.lower(), output
    return output


def shim_path():
    base = Path(xlings_home()) / "subos"
    subos = os.environ.get("XLINGS_TEST_SUBOS")
    for name in ([subos] if subos else ["current", "default"]):
        directory = base / name / "bin"
        if directory.is_dir():
            return directory / ("sk.exe" if os.name == "nt" else "sk")
    pytest.fail("Missing active subos bin directory")


def run_sk(*args, input=None):
    env = os.environ.copy()
    env.pop("SKIM_DEFAULT_OPTIONS", None)
    return subprocess.run([str(shim_path()), *args], input=input, capture_output=True,
                          text=True, encoding="utf-8", env=env, timeout=20)


class TestStatic:
    @pytest.mark.static
    def test_metadata(self):
        meta = parse_xpkg(PKG_FILE)
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_valid_xvm_node_kinds(meta)
        assert_config_registers_package_name(meta)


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
        xlings("config", "--add-xpkg", str(ROOT / PKG_FILE))
        assert "skim" in xlings("search", under_test("skim"), "--agent")


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install_and_uninstall(self):
        target = under_test("skim", os.environ.get("XLINGS_TEST_VERSION", VERSION))
        xlings("install", target, "--yes", "--agent")
        shim = shim_path()
        assert shim.is_file(), f"Missing sk shim: {shim}"
        exe = "sk.exe" if os.name == "nt" else "sk"
        payloads = [p for p in (Path(xlings_home()) / "data" / "xpkgs").glob("*-x-skim/*")
                    if (p / exe).is_file()]
        assert payloads, "Installation must land the executable, not only metadata"
        for directory in payloads:
            assert (directory / "LICENSE").is_file()
            assert (directory / "man/man1/sk.1").is_file()
            assert (directory / "shell/completion.bash").is_file()
        result = run_sk("--filter", "^ap", "--exact", input="pear\napple\napricot\n")
        assert result.returncode == 0 and result.stdout.splitlines() == ["apple", "apricot"]
        xlings("remove", target, "--yes", "--agent")
        assert not shim.exists() and not shim.is_symlink()
        assert all(not p.exists() for p in payloads)
        registry = json.loads((shim.parent.parent / ".xlings.json").read_text(encoding="utf-8"))
        assert not (registry.get("workspace") or {}).get("sk")


class TestVerify:
    @pytest.mark.verify
    def test_version_and_help(self):
        result = run_sk("--version")
        assert result.returncode == 0, result.stdout + result.stderr
        assert result.stdout.strip() == "sk " + os.environ.get("XLINGS_TEST_VERSION", VERSION)
        result = run_sk("--help")
        assert result.returncode == 0 and "--filter" in result.stdout

    @pytest.mark.verify
    def test_exact_prefix_filter(self):
        result = run_sk("--filter", "^ap", "--exact", input="pear\napple\nmaple\napricot\n")
        assert result.returncode == 0, result.stderr
        assert result.stdout.splitlines() == ["apple", "apricot"]
        missing = run_sk("--filter", "nonexistent", input="pear\napple\n")
        assert missing.returncode == 1 and missing.stdout == "", missing.stderr

    @pytest.mark.verify
    @pytest.mark.skipif(os.name == "nt", reason="POSIX controlling-terminal probe")
    @pytest.mark.parametrize("key,expected,status", [(b"\r", "apple\n", 0), (b"\x03", "", 130)])
    def test_interactive_selection_and_abort(self, tmp_path, key, expected, status):
        import select
        import shlex
        import signal
        import termios
        import time

        source = tmp_path / "candidates.txt"
        selected = tmp_path / "selected.txt"
        ready = tmp_path / "match-ready"
        source.write_text("pear\napple\napricot\n", encoding="utf-8")
        executable = str(shim_path())
        pid, terminal = os.forkpty()
        if pid == 0:
            termios.tcsetwinsize(2, (24, 80))
            with source.open("rb") as stdin, selected.open("wb") as stdout:
                os.dup2(stdin.fileno(), 0)
                os.dup2(stdout.fileno(), 1)
            env = os.environ.copy()
            env["TERM"] = "xterm-256color"
            env.pop("SKIM_DEFAULT_OPTIONS", None)
            os.execve(executable, [executable, "--query", "apple", "--no-mouse",
                                  "--bind", "one:execute-silent(touch "
                                  + shlex.quote(str(ready)) + ")"], env)
        screen = bytearray()
        reaped = False
        try:
            deadline = time.monotonic() + 10
            # Match-count updates are terminal deltas, not complete text frames.
            # The real one-match event synchronizes the subsequent keyboard input.
            while not ready.is_file() and time.monotonic() < deadline:
                if select.select([terminal], [], [], 0.1)[0]:
                    screen.extend(os.read(terminal, 65536))
            assert ready.is_file() and b"apple" in screen, screen
            os.write(terminal, key)
            while time.monotonic() < deadline:
                done, outcome = os.waitpid(pid, os.WNOHANG)
                if done:
                    reaped = True
                    assert os.waitstatus_to_exitcode(outcome) == status, screen
                    break
                if select.select([terminal], [], [], 0.1)[0]:
                    try:
                        screen.extend(os.read(terminal, 65536))
                    except OSError:
                        pass  # A closed PTY returns EIO on Linux.
            assert reaped, "sk did not exit after the selection/abort key"
            assert selected.read_text(encoding="utf-8") == expected
        finally:
            if not reaped:
                os.kill(pid, signal.SIGKILL)
                os.waitpid(pid, 0)
            os.close(terminal)
