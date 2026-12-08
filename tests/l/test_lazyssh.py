"""lazyssh metadata, isolation, lifecycle and safe SSH-config browsing."""
import os
from pathlib import Path
import re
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
    assert_platform_supported,
    assert_required_fields,
    assert_uses_new_api,
    assert_valid_spec,
    assert_valid_type,
    assert_valid_xvm_node_kinds,
    assert_xim_add_succeeds,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG_FILE = "pkgs/l/lazyssh.lua"
VERSION = "0.3.0"


@pytest.mark.static
def test_metadata():
    meta = parse_xpkg(PKG_FILE)
    assert_required_fields(meta)
    assert_valid_spec(meta)
    assert_valid_type(meta)
    assert_no_typos(PKG_FILE)
    assert_valid_xvm_node_kinds(meta)
    assert_config_registers_package_name(meta)
    for platform in ("linux", "macosx", "windows"):
        assert_platform_supported(meta, platform)


@pytest.mark.isolation
@pytest.mark.parametrize("check", [
    assert_no_exec_xvm, assert_no_bashrc_modification,
    assert_no_direct_path_modification, assert_no_direct_pkg_manager,
    assert_uses_new_api,
])
def test_isolation(check):
    check(PKG_FILE)


@pytest.mark.index
def test_index():
    assert_xim_add_succeeds(PKG_FILE)


@pytest.mark.lifecycle
def test_install():
    assert_install_succeeds(under_test("lazyssh", VERSION))


@pytest.fixture
def executable():
    suffix = ".exe" if os.name == "nt" else ""
    base = Path(xlings_home()) / "subos"
    for subos in ("current", "default"):
        shim = base / subos / "bin" / ("lazyssh" + suffix)
        if shim.is_file():
            return str(shim)
    pytest.fail("lazyssh shim missing; run the lifecycle test first")


@pytest.fixture
def isolated_user(tmp_path):
    home = tmp_path / "home"
    home.mkdir()
    ssh = home / ".ssh"
    ssh.mkdir(mode=0o700)
    config = ssh / "config"
    config.write_text(
        "# synthetic config, never connect\n"
        "Host xim-offline-test\n"
        "    HostName 192.0.2.1\n"
        "    User isolated-user\n"
        "    Port 2222\n"
        "    IdentityFile none\n"
        "    IdentityAgent none\n",
        encoding="utf-8",
    )
    env = os.environ.copy()
    env.update(HOME=str(home), USERPROFILE=str(home),
               XDG_CONFIG_HOME=str(home / "config"),
               XDG_DATA_HOME=str(home / "data"),
               XDG_CACHE_HOME=str(home / "cache"), TERM="xterm-256color")
    env.pop("SSH_AUTH_SOCK", None)
    env.pop("SSH_AGENT_PID", None)
    return home, config, env


@pytest.mark.verify
def test_help(executable, isolated_user):
    _, config, env = isolated_user
    before = config.read_bytes()
    result = subprocess.run([executable, "--help"], env=env, capture_output=True,
                            text=True, timeout=15)
    if result.returncode != 0:
        # Keep shim failures fatal, but expose whether the installed program
        # itself fails too (rather than hiding an xvm routing/runtime failure).
        namespace = under_test("lazyssh").split(":", 1)[0]
        suffix = ".exe" if os.name == "nt" else ""
        payload = (Path(xlings_home()) / "data" / "xpkgs"
                   / (namespace + "-x-lazyssh") / VERSION / "bin" / ("lazyssh" + suffix))
        direct = subprocess.run([str(payload), "--help"], env=env,
                                capture_output=True, text=True, timeout=15)
        pytest.fail(f"shim help failed: {result!r}; payload help: {direct!r}")
    assert "Lazy SSH server picker TUI" in result.stdout
    assert "lazyssh [flags]" in result.stdout
    assert config.read_bytes() == before


@pytest.mark.verify
@pytest.mark.skipif(os.name == "nt", reason="PTY harness uses POSIX controlling terminals")
def test_browse_synthetic_ssh_config(executable, isolated_user):
    """Render the real TUI, observe the configured host, and quit without SSH."""
    import errno
    import fcntl
    import pty
    import select
    import signal
    import struct
    import termios

    home, config, env = isolated_user
    before = config.read_bytes()
    pid, master = pty.fork()
    if pid == 0:
        os.execvpe(executable, [executable], env)
    fcntl.ioctl(master, termios.TIOCSWINSZ, struct.pack("HHHH", 40, 140, 0, 0))
    chunks = bytearray()
    status = None
    try:
        deadline = time.monotonic() + 15
        while time.monotonic() < deadline:
            if select.select([master], [], [], 0.1)[0]:
                try:
                    data = os.read(master, 65536)
                except OSError as exc:
                    if exc.errno == errno.EIO:
                        break
                    raise
                if not data:
                    break
                chunks.extend(data)
                plain = re.sub(r"\x1b\[[0-?]*[ -/]*[@-~]", "", chunks.decode(errors="replace"))
                if all(value in plain for value in ("xim-offline-test", "192.0.2.1", "isolated-user", VERSION)):
                    break
        plain = re.sub(r"\x1b\[[0-?]*[ -/]*[@-~]", "", chunks.decode(errors="replace"))
        assert "xim-offline-test" in plain, plain
        assert "192.0.2.1" in plain, plain
        assert "isolated-user" in plain, plain
        assert VERSION in plain, plain
        os.write(master, b"q")
        deadline = time.monotonic() + 5
        while time.monotonic() < deadline:
            done, status = os.waitpid(pid, os.WNOHANG)
            if done:
                break
            status = None
            if select.select([master], [], [], 0.05)[0]:
                try:
                    os.read(master, 65536)
                except OSError as exc:
                    if exc.errno != errno.EIO:
                        raise
        assert status is not None, "TUI did not quit on q"
        assert os.waitstatus_to_exitcode(status) == 0
    finally:
        os.close(master)
        if status is None:
            os.kill(pid, signal.SIGKILL)
            os.waitpid(pid, 0)
    assert config.read_bytes() == before
    assert sorted(p.name for p in config.parent.iterdir()) == ["config"]
    assert not (home / ".ssh" / "known_hosts").exists()
