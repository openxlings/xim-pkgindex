"""Ultimate Plumber: isolated registration, installation and real terminal pipelines."""
import errno
import os
import re
import select
import shutil
import signal
import struct
import subprocess
import time
from pathlib import Path

import pytest

from tests.lib.assertions import (
    assert_config_registers_package_name,
    assert_install_succeeds,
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
    assert_xim_add_succeeds,
)
from tests.lib.platform_utils import current_platform, under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "up"
PKG_FILE = "pkgs/u/up.lua"
VERSION = "0.4"
SUPPORTED = pytest.mark.skipif(
    current_platform() not in ("linux", "macosx"), reason="up has POSIX-only assets"
)


class TestStatic:
    @pytest.mark.static
    def test_recipe(self):
        meta = parse_xpkg(PKG_FILE)
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_valid_xvm_node_kinds(meta)
        assert_config_registers_package_name(meta)
        assert_no_typos(PKG_FILE)


class TestIsolation:
    @pytest.mark.isolation
    def test_isolation(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)


class TestIndex:
    @pytest.mark.index
    def test_registration(self):
        assert_xim_add_succeeds(PKG_FILE)


@SUPPORTED
class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test(PKG, os.environ.get("XLINGS_TEST_VERSION", VERSION)))


def up_shim():
    subos = os.environ.get("XLINGS_TEST_SUBOS", "default")
    binary = Path(xlings_home()) / "subos" / subos / "bin" / PKG
    assert binary.is_file(), f"up shim missing: {binary}"
    return str(binary)


@SUPPORTED
@pytest.mark.verify
class TestVerify:
    def test_release_identification(self):
        # Up v0.4 has no --version option: its help includes the version.
        result = subprocess.run([up_shim(), "--help"], capture_output=True, text=True, timeout=5)
        assert result.returncode == 2, result.stderr  # Up's pflag help exits with status 2.
        assert "VERSION: " + os.environ.get("XLINGS_TEST_VERSION", VERSION) in result.stderr

    def test_interactive_pipeline_preview_and_saved_script(self, tmp_path):
        """Type a pipeline in the real TUI, inspect its result, save it and replay it."""
        import fcntl
        import pty
        import termios

        binary = up_shim()
        shell = shutil.which("sh")
        assert shell, "a POSIX shell is required by up"
        sample = "alpha\nbeta\n"
        input_file = tmp_path / "input.txt"
        input_file.write_text(sample, encoding="utf-8")
        script = tmp_path / "pipeline.sh"
        pipeline = (
            "while read -r item; do printf 'selected:%s\\n' \"$item\"; done"
            " | while read -r item; do printf '%s:done\\n' \"$item\"; done"
        )
        pid, master = pty.fork()
        if pid == 0:
            fcntl.ioctl(1, termios.TIOCSWINSZ, struct.pack("HHHH", 24, 160, 0, 0))
            with input_file.open("rb") as source:
                os.dup2(source.fileno(), 0)
            os.chdir(tmp_path)
            os.execve(binary, [binary, "--no-colors", "--output-script", str(script)],
                      {**os.environ, "TERM": "xterm", "SHELL": shell})

        screen = bytearray()
        reaped = False

        def wait_for(text):
            deadline = time.monotonic() + 10
            while time.monotonic() < deadline:
                ready, _, _ = select.select([master], [], [], 0.1)
                if ready:
                    try:
                        chunk = os.read(master, 65536)
                    except OSError as error:
                        if error.errno == errno.EIO:
                            break
                        raise
                    if not chunk:
                        break
                    screen.extend(chunk)
                    rendered = re.sub(rb"\x1b\[[0-?]*[ -/]*[@-~]", b"", screen)
                    if text.encode() in rendered:
                        return
            pytest.fail(f"up did not display {text!r}: {screen[-3000:]!r}")

        try:
            wait_for("alpha")
            os.write(master, pipeline.encode() + b"\r")
            wait_for("selected:alpha:done")
            wait_for("selected:beta:done")
            os.write(master, b"\x18")  # Ctrl-X saves the pipeline and exits.
            deadline = time.monotonic() + 5
            while time.monotonic() < deadline:
                done, status = os.waitpid(pid, os.WNOHANG)
                if done:
                    reaped = True
                    assert os.waitstatus_to_exitcode(status) == 0
                    break
                time.sleep(0.05)
            assert reaped, "up did not exit after Ctrl-X"
            assert script.is_file(), "Ctrl-X did not save the pipeline"
            result = subprocess.run([str(script)], input=sample, capture_output=True,
                                    text=True, timeout=5, cwd=tmp_path)
            assert result.returncode == 0, result.stderr
            assert result.stdout == "selected:alpha:done\nselected:beta:done\n"
        finally:
            if not reaped:
                os.kill(pid, signal.SIGKILL)
                os.waitpid(pid, 0)
            os.close(master)
