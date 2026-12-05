"""hwatch: isolated installation, bounded output watching, and a real TUI."""
import os
from pathlib import Path
import re
import shlex
import subprocess
import sys
import time

import pytest

from tests.lib.assertions import (
    assert_config_registers_package_name,
    assert_install_succeeds,
    assert_no_bashrc_modification,
    assert_no_direct_path_modification,
    assert_no_direct_pkg_manager,
    assert_no_exec_xvm,
    assert_no_typos,
    assert_platform_supported,
    assert_required_fields,
    assert_uses_new_api,
    assert_valid_spec,
    assert_valid_type,
    assert_valid_xvm_node_kinds,
    assert_xim_add_succeeds,
    assert_xvm_registered,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "hwatch"
PKG_FILE = "pkgs/h/hwatch.lua"
VERSION = "0.4.2"
ROOT = Path(__file__).resolve().parents[2]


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
        for platform in ("linux", "macosx", "windows"):
            assert_platform_supported(meta, platform)


class TestIsolation:
    @pytest.mark.isolation
    def test_subos_compliance(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        source = (ROOT / PKG_FILE).read_text(encoding="utf-8")
        assert not re.search(r"\b(?:path\.|is_host\(|os\.host\(|raise\()", source)
        assert set(re.findall(r'import\("([^"]+)"\)', source)) <= {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.xvm",
            "xim.pkgindex.payload",
        }


class TestIndex:
    @pytest.mark.index
    def test_register(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test(PKG, VERSION))


@pytest.fixture
def shim():
    base = Path(xlings_home()) / "subos"
    subos = os.environ.get("XLINGS_TEST_SUBOS")
    if not subos:
        subos = "current" if (base / "current").exists() else "default"
    path = base / subos / "bin" / (PKG + (".exe" if os.name == "nt" else ""))
    assert path.is_file(), f"missing hwatch shim: {path}"
    return path


class TestVerify:
    @pytest.mark.verify
    def test_version(self, shim):
        result = subprocess.run([str(shim), "--version"], capture_output=True,
                                text=True, timeout=10, check=True)
        assert f"hwatch {VERSION}" in result.stdout
        assert_xvm_registered(PKG)

    @pytest.mark.verify
    def test_watch_changes(self, shim, tmp_path):
        # Direct execution avoids assuming sh exists on Windows. Changing the
        # second line exercises real multiline command output, not CLI help.
        script = tmp_path / "changing output.py"
        script.write_text(
            "from pathlib import Path\n"
            "p = Path(__file__).with_suffix('.state')\n"
            "n = int(p.read_text()) + 1 if p.exists() else 0\n"
            "p.write_text(str(n))\n"
            "print('stable-line')\n"
            "print('before-change' if n == 0 else 'after-change')\n",
            encoding="utf-8",
        )
        # hwatch --exec parses a shell_words command string, even on Windows.
        # Preserve backslashes and spaces through that parser, not cmd.exe.
        command = shlex.join([sys.executable, str(script)])
        with (tmp_path / "watch.log").open("w+", encoding="utf-8") as output:
            process = subprocess.Popen(
                [str(shim), "--batch", "--interval", "0.1", "--chgexit=1",
                 "--exec", "--", command],
                cwd=tmp_path, stdout=output, stderr=subprocess.STDOUT,
            )
            try:
                code = process.wait(timeout=15)
            except subprocess.TimeoutExpired:
                # Windows' xlings shim launches a child: stop the tree, not
                # just its waiting dispatcher, and never wait on child pipes.
                if os.name == "nt":
                    subprocess.run(["taskkill", "/PID", str(process.pid), "/T", "/F"],
                                   capture_output=True, timeout=10, check=True)
                else:
                    process.kill()
                process.wait(timeout=5)
                raise
            output.seek(0)
            text = output.read()
        assert code == 0, text
        assert "stable-line" in text
        assert "before-change" in text
        assert "after-change" in text
        assert int(script.with_suffix(".state").read_text()) >= 1

    @pytest.mark.verify
    @pytest.mark.skipif(os.name == "nt", reason="POSIX PTY; Windows uses batch functional verification")
    def test_tui_displays_output_and_quits(self, shim, tmp_path):
        import fcntl
        import pty
        import select
        import struct
        import termios

        # The marker is absent from argv, so observing it proves the command
        # ran and the UI rendered its output rather than just its title.
        marker = "hwatch-payload-visible"
        script = tmp_path / "output.py"
        script.write_text(f"print({marker!r})\n", encoding="utf-8")
        pid, fd = pty.fork()
        if pid == 0:
            os.environ["TERM"] = "xterm-256color"
            os.execv(str(shim), [str(shim), "--interval", "0.1", "--exec", "--",
                                shlex.join([sys.executable, str(script)])])
        output = bytearray()
        exited = False
        try:
            fcntl.ioctl(fd, termios.TIOCSWINSZ, struct.pack("HHHH", 30, 120, 0, 0))
            deadline = time.monotonic() + 10
            while marker.encode() not in output and time.monotonic() < deadline:
                if select.select([fd], [], [], 0.1)[0]:
                    output.extend(os.read(fd, 65536))
            assert marker.encode() in output, output.decode(errors="replace")
            assert b"\x1b[" in output, "expected terminal rendering"
            os.write(fd, b"q")
            deadline = time.monotonic() + 5
            while b"Exit hwatch?" not in output and time.monotonic() < deadline:
                if select.select([fd], [], [], 0.1)[0]:
                    output.extend(os.read(fd, 65536))
            assert b"Exit hwatch?" in output, output.decode(errors="replace")
            os.write(fd, b"y")
            deadline = time.monotonic() + 5
            while time.monotonic() < deadline:
                child, status = os.waitpid(pid, os.WNOHANG)
                if child:
                    exited = True
                    assert os.waitstatus_to_exitcode(status) == 0
                    break
                # Drain the PTY so a pending repaint cannot block exit.
                if select.select([fd], [], [], 0.1)[0]:
                    try:
                        os.read(fd, 65536)
                    except OSError:
                        pass
            assert exited, "hwatch did not quit after confirmation"
        finally:
            if not exited:
                import signal
                os.kill(pid, signal.SIGKILL)
                os.waitpid(pid, 0)
            os.close(fd)

    @pytest.mark.verify
    @pytest.mark.skipif(os.name != "nt", reason="Windows app-local CRT")
    def test_windows_runtime(self):
        namespace = under_test(PKG).split(":", 1)[0]
        version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        payload = Path(xlings_home()) / "data" / "xpkgs" / f"{namespace}-x-{PKG}" / version
        assert (payload / "bin" / "hwatch.exe").is_file()
        assert (payload / "bin" / "vcruntime140.dll").is_file()
