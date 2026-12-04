"""Install bed and exercise its real binary-editing terminal interface."""
import errno
import os
from pathlib import Path
import select
import struct
import subprocess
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
    assert_required_fields,
    assert_uses_new_api,
    assert_valid_spec,
    assert_valid_type,
    assert_valid_xvm_node_kinds,
    assert_xim_add_succeeds,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "bed"
PKG_FILE = "pkgs/b/bed.lua"
VERSION = "0.2.9"


@pytest.mark.static
def test_recipe_contract():
    meta = parse_xpkg(PKG_FILE)
    assert_required_fields(meta)
    assert_valid_spec(meta)
    assert_valid_type(meta)
    assert_valid_xvm_node_kinds(meta)
    assert_config_registers_package_name(meta)
    assert_no_typos(PKG_FILE)


@pytest.mark.isolation
def test_subos_isolation():
    assert_no_exec_xvm(PKG_FILE)
    assert_no_bashrc_modification(PKG_FILE)
    assert_no_direct_path_modification(PKG_FILE)
    assert_no_direct_pkg_manager(PKG_FILE)
    assert_uses_new_api(PKG_FILE)


@pytest.mark.index
def test_index_registration():
    assert_xim_add_succeeds(PKG_FILE)


@pytest.mark.lifecycle
def test_install():
    assert_install_succeeds(under_test(PKG, os.environ.get("XLINGS_TEST_VERSION", VERSION)))


@pytest.fixture
def binary():
    root = Path(xlings_home()) / "subos"
    subos = os.environ.get("XLINGS_TEST_SUBOS")
    if not subos:
        subos = "current" if (root / "current").exists() else "default"
    executable = root / subos / "bin" / ("bed.exe" if os.name == "nt" else "bed")
    assert executable.is_file(), f"missing bed shim: {executable}"
    return str(executable)


@pytest.mark.verify
def test_version(binary):
    result = subprocess.run([binary, "--version"], capture_output=True, text=True, timeout=15)
    assert result.returncode == 0, result.stderr
    assert result.stdout.startswith("bed " + os.environ.get("XLINGS_TEST_VERSION", VERSION) + " ")


@pytest.mark.verify
def test_rejects_multiple_input_files(binary, tmp_path):
    first, second = tmp_path / "first.bin", tmp_path / "second.bin"
    first.write_bytes(b"\x00\xff")
    second.write_bytes(b"\x80\x01")
    result = subprocess.run([binary, str(first), str(second)], capture_output=True, text=True, timeout=15)
    assert result.returncode != 0
    assert "too many files" in result.stderr
    assert first.read_bytes() == b"\x00\xff"
    assert second.read_bytes() == b"\x80\x01"


@pytest.mark.verify
@pytest.mark.skipif(os.name == "nt", reason="POSIX PTY; Windows has no termios/pty")
def test_edit_binary_save_and_quit(binary, tmp_path):
    # Keep POSIX-only imports inside the skipped test so Windows can collect it.
    import fcntl
    import pty
    import termios

    original = b"\x00\xff\x80\x01binary\x00\xfe"
    target = tmp_path / "edit.bin"
    target.write_bytes(original)
    master, slave = pty.openpty()
    fcntl.ioctl(slave, termios.TIOCSWINSZ, struct.pack("HHHH", 24, 100, 0, 0))

    def controlling_terminal():
        fcntl.ioctl(0, termios.TIOCSCTTY, 0)

    process = None
    screen = bytearray()
    try:
        process = subprocess.Popen(
            [binary, str(target)], stdin=slave, stdout=slave, stderr=slave,
            env={**os.environ, "TERM": "xterm-256color"},
            start_new_session=True, preexec_fn=controlling_terminal,
        )
        os.close(slave)
        slave = None
        deadline = time.monotonic() + 15
        while time.monotonic() < deadline:
            if select.select([master], [], [], 0.1)[0]:
                screen.extend(os.read(master, 65536))
                if b"edit.bin" in screen:
                    break
            assert process.poll() is None, screen.decode(errors="replace")
        else:
            pytest.fail("bed did not render the binary file: " + screen.decode(errors="replace"))

        def expect_rendered(marker):
            rendered = bytearray()
            deadline = time.monotonic() + 10
            while time.monotonic() < deadline:
                if select.select([master], [], [], 0.1)[0]:
                    chunk = os.read(master, 65536)
                    screen.extend(chunk)
                    rendered.extend(chunk)
                    if marker in rendered:
                        return
                assert process.poll() is None, screen.decode(errors="replace")
            pytest.fail(f"bed did not render {marker!r}: " + screen.decode(errors="replace"))

        # Mode selection is asynchronous in bed; wait for its redraw before
        # sending keys belonging to the next mode instead of pasting a burst.
        os.write(master, b"x")
        expect_rendered(b"+")
        os.write(master, b":")
        expect_rendered(b":")
        os.write(master, b"wq")
        expect_rendered(b"wq")
        os.write(master, b"\r")
        deadline = time.monotonic() + 15
        while process.poll() is None and time.monotonic() < deadline:
            if select.select([master], [], [], 0.1)[0]:
                try:
                    screen.extend(os.read(master, 65536))
                except OSError as error:
                    if error.errno != errno.EIO:
                        raise
                    break
        try:
            code = process.wait(timeout=5)
        except subprocess.TimeoutExpired:
            pytest.fail("bed did not exit: " + screen.decode(errors="replace"))
        assert code == 0, screen.decode(errors="replace")
        assert target.read_bytes() == original[1:]
    finally:
        if process is not None and process.poll() is None:
            process.kill()
            process.wait(timeout=5)
        if slave is not None:
            os.close(slave)
        os.close(master)
