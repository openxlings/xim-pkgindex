"""Validate the nnn recipe and select a real file through its terminal UI."""
import os
from pathlib import Path
import select
import signal
import time

import pytest

from tests.lib.assertions import (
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
    assert_xim_add_succeeds,
)
from tests.lib.platform_utils import current_arch, current_platform, under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

RECIPE = "pkgs/n/nnn.lua"
SUPPORTED = pytest.mark.skipif(
    current_platform() != "linux" or current_arch() != "x86_64",
    reason="The verified upstream binary supports Linux x86_64 only",
)


@pytest.mark.static
def test_metadata():
    meta = parse_xpkg(RECIPE)
    assert_required_fields(meta)
    assert_valid_spec(meta)
    assert_valid_type(meta)
    assert_no_typos(RECIPE)


@pytest.mark.isolation
@pytest.mark.parametrize("check", [
    assert_no_exec_xvm,
    assert_no_bashrc_modification,
    assert_no_direct_path_modification,
    assert_no_direct_pkg_manager,
    assert_uses_new_api,
])
def test_subos_isolation(check):
    check(RECIPE)


@pytest.mark.index
def test_register():
    assert_xim_add_succeeds(RECIPE)


@pytest.mark.lifecycle
@SUPPORTED
def test_install():
    assert_install_succeeds(under_test("nnn"))


@pytest.mark.verify
@SUPPORTED
def test_picker_selects_file(tmp_path):
    import pty

    bindirs = [Path(xlings_home()) / "subos" / name / "bin" for name in ("current", "default")]
    executable = next((d / "nnn" for d in bindirs if (d / "nnn").is_file()), None)
    assert executable is not None, "nnn shim is missing from the isolated SubOS"
    directory = tmp_path / "files"
    directory.mkdir()
    chosen = directory / "chosen.txt"
    chosen.write_text("selected through nnn\n")
    config = tmp_path / "config"
    config.mkdir()
    selection = tmp_path / "selection"
    env = {k: v for k, v in os.environ.items() if not k.startswith("NNN_")}
    env.update(TERM="xterm", HOME=str(tmp_path), XDG_CONFIG_HOME=str(config), TMPDIR=str(tmp_path))

    pid, master = pty.fork()
    if pid == 0:
        os.execve(str(executable), [str(executable), "-Q", "-C", "-p", str(selection), str(directory)], env)

    reaped = False
    output = bytearray()
    try:
        deadline = time.monotonic() + 10
        while b"chosen.txt" not in output and time.monotonic() < deadline:
            if select.select([master], [], [], 0.1)[0]:
                try:
                    output.extend(os.read(master, 65536))
                except OSError:
                    break
        assert b"chosen.txt" in output, f"nnn did not display the file: {output!r}"
        os.write(master, b" q")  # Select the highlighted file, then quit picker mode.
        deadline = time.monotonic() + 10
        while time.monotonic() < deadline:
            done, status = os.waitpid(pid, os.WNOHANG)
            if done:
                reaped = True
                assert os.waitstatus_to_exitcode(status) == 0
                break
            if select.select([master], [], [], 0.1)[0]:
                try:
                    os.read(master, 65536)
                except OSError:
                    pass
        assert reaped, "nnn did not exit after accepting the selection"
        assert selection.read_text().splitlines() == [str(chosen)]
    finally:
        if not reaped:
            os.kill(pid, signal.SIGKILL)
            os.waitpid(pid, 0)
        os.close(master)
