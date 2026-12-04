"""dekit metadata, isolation, and real task execution through the installed shim."""
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import time

import pytest

from tests.lib.xpkg_parser import parse_xpkg
from tests.lib.assertions import (
    assert_required_fields, assert_valid_spec, assert_valid_type, assert_no_typos,
    assert_config_registers_package_name, assert_valid_xvm_node_kinds,
    assert_no_exec_xvm, assert_no_bashrc_modification,
    assert_no_direct_path_modification, assert_uses_new_api,
    assert_no_direct_pkg_manager, assert_xvm_registered,
)
from tests.lib.platform_utils import under_test, xlings_home

PKG = "dekit"
PKG_FILE = "pkgs/d/dekit.lua"
VERSION = "0.11.0"
REPO = Path(__file__).resolve().parents[2]


def _xlings(*args):
    suffix = ".exe" if os.name == "nt" else ""
    binary = Path(xlings_home()) / "bin" / ("xlings" + suffix)
    command = str(binary) if binary.is_file() else shutil.which("xlings")
    assert command, "xlings must be on PATH"
    result = subprocess.run([command, *args], capture_output=True, text=True,
                            encoding="utf-8", errors="replace", timeout=180)
    output = result.stdout + result.stderr
    assert result.returncode == 0 and "[error]" not in output.lower(), output
    return output


def _shim():
    base = Path(xlings_home()) / "subos"
    subos = os.environ.get("XLINGS_TEST_SUBOS", "current")
    bindir = base / subos / "bin"
    if not bindir.is_dir() and subos == "current":
        bindir = base / "default" / "bin"
    shim = bindir / ("dekit.exe" if os.name == "nt" else "dekit")
    assert shim.is_file(), f"Missing installed shim: {shim}"
    return str(shim)


class TestStatic:
    @pytest.mark.static
    def test_metadata(self):
        meta = parse_xpkg(PKG_FILE)
        for assertion in (assert_required_fields, assert_valid_spec, assert_valid_type,
                          assert_config_registers_package_name, assert_valid_xvm_node_kinds):
            assertion(meta)
        assert_no_typos(PKG_FILE)
        assert meta.spec == "2"
        assert meta.programs == ["dekit"]
        assert set(meta.platforms) == {"linux", "macosx", "windows"}


class TestIsolation:
    @pytest.mark.isolation
    def test_hook_policy(self):
        for assertion in (assert_no_exec_xvm, assert_no_bashrc_modification,
                          assert_no_direct_path_modification, assert_uses_new_api,
                          assert_no_direct_pkg_manager):
            assertion(PKG_FILE)
        src = (REPO / PKG_FILE).read_text(encoding="utf-8")
        assert set(re.findall(r'import\("([^"]+)"\)', src)) <= {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.xvm",
            "xim.pkgindex.payload", "xim.pkgindex.shell",
        }
        assert not re.search(r'\b(?:path\.|is_host\(|os\.host\(|raise\()', src)


class TestIndex:
    @pytest.mark.index
    def test_register(self):
        _xlings("config", "--add-xpkg", str(REPO / PKG_FILE), "--agent")


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        _xlings("install", under_test(PKG), "--yes", "--agent")
        assert _shim()


@pytest.fixture
def project(tmp_path):
    root = tmp_path / "task project"
    root.mkdir()
    # macOS Unix sockets have a short SUN_LEN; pytest's native temp root can
    # already exceed it before dekit adds its socket name.
    runtime_dir = tempfile.TemporaryDirectory(prefix="dk-", dir="/tmp" if os.name != "nt" else None)
    runtime = Path(runtime_dir.name)
    env = dict(os.environ, DEKIT_DATA_DIR=str(tmp_path / "data"),
               XDG_RUNTIME_DIR=str(runtime), XDG_CONFIG_HOME=str(tmp_path / "config"),
               APPDATA=str(tmp_path / "config"), TERM="xterm-256color")
    marker = root / "result.txt"
    child = root / "child.py"
    child.write_text("from pathlib import Path\n"
                     "Path('result.txt').write_text('dekit executed task', encoding='utf-8')\n"
                     "print('DEKIT_TASK_OK', flush=True)\n", encoding="utf-8")
    # A YAML flow-style array is also JSON: the Python executable is supplied by
    # the test harness, not an undeclared runtime dependency of the package.
    argv = json.dumps([sys.executable, str(child)])
    (root / "dekit.yaml").write_text(
        "tasks:\n  smoke:\n    type: job\n    pty: false\n"
        f"    cmd: {argv}\n    autostart: true\n", encoding="utf-8")
    binary = _shim()

    def run(*args):
        result = subprocess.run([binary, "-C", str(root), *args], env=env,
                                capture_output=True, text=True, encoding="utf-8",
                                errors="replace", timeout=20)
        assert result.returncode == 0, result.stdout + result.stderr
        return result.stdout

    try:
        run("up")
        run("wait", "smoke", "--for", "exit", "--timeout", "10s")
        yield root, env, marker, run
    finally:
        # Only the runner for this throwaway project is ever selected.
        subprocess.run([binary, "-C", str(root), "runner", "stop"], env=env,
                       capture_output=True, timeout=20)
        runtime_dir.cleanup()


class TestVerify:
    @pytest.mark.verify
    def test_version(self):
        result = subprocess.run([_shim(), "--version"], capture_output=True,
                                text=True, timeout=10)
        assert result.returncode == 0, result.stderr
        assert os.environ.get("XLINGS_TEST_VERSION", VERSION) in result.stdout

    @pytest.mark.verify
    def test_registration(self, monkeypatch):
        if not os.environ.get("XLINGS_TEST_SUBOS"):
            monkeypatch.setenv("XLINGS_TEST_SUBOS", "current")
        assert_xvm_registered(PKG)

    @pytest.mark.verify
    def test_task_execution_and_logs(self, project):
        _, _, marker, run = project
        assert marker.read_text(encoding="utf-8") == "dekit executed task"
        tasks = json.loads(run("ls", "--json"))["tasks"]
        task = next(t for t in tasks if t["path"] == "smoke")
        assert task["state"] == "done" and task["exit_code"] == 0, task
        assert "DEKIT_TASK_OK" in run("logs", "smoke")

    @pytest.mark.verify
    @pytest.mark.skipif(os.name == "nt", reason="POSIX PTY; Windows task execution is tested above")
    def test_terminal_ui(self, project):
        import fcntl
        import pty
        import select
        import struct
        import termios

        root, env, _, _ = project
        master, slave = pty.openpty()
        fcntl.ioctl(slave, termios.TIOCSWINSZ, struct.pack("HHHH", 28, 100, 0, 0))
        proc = subprocess.Popen([_shim(), "-C", str(root), "attach", "--no-start"],
                                stdin=slave, stdout=slave, stderr=slave, env=env)
        os.close(slave)
        screen = bytearray()
        try:
            deadline = time.monotonic() + 10
            while time.monotonic() < deadline:
                if select.select([master], [], [], 0.1)[0]:
                    try:
                        screen.extend(os.read(master, 65536))
                    except OSError:
                        break
                if b"smoke" in screen and b"Tasks" in screen:
                    break
            assert b"smoke" in screen and b"Tasks" in screen, screen.decode(errors="replace")
            os.write(master, b"\x01d")  # documented detach binding
            # Keep draining while it restores the terminal. macOS PTYs have a
            # small output buffer; waiting without reading can block teardown.
            deadline = time.monotonic() + 5
            while proc.poll() is None and time.monotonic() < deadline:
                if select.select([master], [], [], 0.1)[0]:
                    try:
                        screen.extend(os.read(master, 65536))
                    except OSError:
                        break
            assert proc.wait(timeout=1) == 0
        finally:
            if proc.poll() is None:
                proc.kill()
                proc.wait(timeout=5)
            os.close(master)
