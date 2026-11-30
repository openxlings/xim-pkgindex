"""Tests for the official static nnn release and its isolated xvm command."""
import fcntl
import json
import os
from pathlib import Path
import pty
import select
import shutil
import struct
import subprocess
import termios
import time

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
from tests.lib.platform_utils import current_arch, current_platform, under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg


PACKAGE = "nnn"
RECIPE = "pkgs/n/nnn.lua"
VERSION = os.environ.get("XLINGS_TEST_VERSION", "5.3")


def _xlings(*args):
    executable = Path(xlings_home()) / "bin" / "xlings"
    if not executable.is_file():
        executable = shutil.which("xlings")
    assert executable, "missing xlings executable"
    subprocess.run([executable, *args], check=True, timeout=480)


def _linux_x86_64():
    return current_platform() == "linux" and current_arch() in {"x86_64", "AMD64"}


@pytest.mark.static
def test_metadata_and_release_matrix():
    meta = parse_xpkg(RECIPE)
    assert_required_fields(meta)
    assert_valid_spec(meta)
    assert_valid_type(meta)
    assert_valid_xvm_node_kinds(meta)
    assert_no_typos(RECIPE)
    assert meta.spec == "2" and meta.has_xvm_enable
    assert meta.programs == ["nnn"]
    assert set(meta.platforms) == {"linux"}

    lua = shutil.which("lua5.4") or shutil.which("lua")
    assert lua, "Lua is required to inspect the package resource matrix"
    check = r'''
import = function() end
dofile(arg[1])
assert(#package.archs == 1 and package.archs[1] == "x86_64")
local linux = package.xpm.linux
assert(linux.latest.ref == "5.3")
assert(linux["5.3"].sha256.x86_64 == "ba36a4013f6bea3150e27c6ecfd550ce77abb6c90d6aa376466ec60d17ac3345")
assert(linux.source == "https://github.com/jarun/nnn/releases/download/v${version}/${name}-musl-static-${version}.${arch}.tar.gz")
'''
    subprocess.run([lua, "-", RECIPE], input=check, text=True, check=True)


@pytest.mark.isolation
def test_hooks_respect_subos_isolation():
    assert_no_bashrc_modification(RECIPE)
    assert_no_direct_path_modification(RECIPE)
    assert_no_direct_pkg_manager(RECIPE)
    assert_no_exec_xvm(RECIPE)
    assert_uses_new_api(RECIPE)


@pytest.mark.index
def test_register_recipe():
    _xlings("config", "--add-xpkg", str(Path(RECIPE).resolve()))


@pytest.mark.lifecycle
def test_install_package():
    if not _linux_x86_64():
        pytest.skip("nnn publishes only a Linux x86_64 binary")
    _xlings("install", under_test(PACKAGE, VERSION), "-y")


@pytest.mark.verify
def test_xvm_shim_opens_offline_directory_browser(tmp_path):
    if not _linux_x86_64():
        pytest.skip("nnn publishes only a Linux x86_64 binary")

    home = Path(xlings_home())
    subos = home / "subos"
    active = os.environ.get("XLINGS_TEST_SUBOS")
    if not active:
        active = "current" if (subos / "current" / "bin").is_dir() else "default"
    bindir = subos / active / "bin"
    shim = bindir / "nnn"
    assert shim.is_file(), f"missing installed xvm shim: {shim}"

    browse_dir = tmp_path / "browse"
    browse_dir.mkdir()
    (browse_dir / "offline-note.txt").write_text("available without network\n", encoding="utf-8")
    app_home = tmp_path / "app-home"
    app_home.mkdir()
    for directory in (app_home / ".config", app_home / ".local" / "share", app_home / ".cache"):
        directory.mkdir(parents=True)
    env = dict(
        os.environ,
        HOME=str(app_home),
        XDG_CONFIG_HOME=str(app_home / ".config"),
        XDG_DATA_HOME=str(app_home / ".local" / "share"),
        XDG_CACHE_HOME=str(app_home / ".cache"),
        PWD=str(browse_dir),
        TERM="xterm",
        LC_ALL="C",
        NNN_PLUG="",
    )

    master, slave = pty.openpty()
    fcntl.ioctl(slave, termios.TIOCSWINSZ, struct.pack("HHHH", 24, 80, 0, 0))
    process = subprocess.Popen(
        [str(shim)], cwd=browse_dir, env=env, stdin=slave, stdout=slave, stderr=slave,
        close_fds=True,
    )
    os.close(slave)
    transcript = bytearray()
    quit_sent = False
    deadline = time.monotonic() + 10
    try:
        while process.poll() is None and time.monotonic() < deadline:
            ready, _, _ = select.select([master], [], [], 0.2)
            if ready:
                try:
                    transcript.extend(os.read(master, 65536))
                except OSError:
                    break
            if not quit_sent and b"offline-note.txt" in transcript:
                os.write(master, b"q")
                quit_sent = True
        if process.poll() is None:
            if not quit_sent:
                os.write(master, b"q")
            process.wait(timeout=5)
        else:
            process.wait(timeout=1)
    finally:
        if process.poll() is None:
            process.kill()
            process.wait(timeout=5)
        os.close(master)

    output = transcript.decode("utf-8", errors="replace")
    assert b"offline-note.txt" in transcript, f"nnn did not display the offline file listing: {output!r}"
    assert process.returncode == 0, f"nnn exited with {process.returncode}: {output!r}"


@pytest.mark.verify
def test_uninstall_removes_xvm_shim():
    if not _linux_x86_64():
        pytest.skip("nnn publishes only a Linux x86_64 binary")
    _xlings("remove", under_test(PACKAGE), "-y")
    home = Path(xlings_home())
    subos = home / "subos"
    active = os.environ.get("XLINGS_TEST_SUBOS")
    if not active:
        active = "current" if (subos / "current" / "bin").is_dir() else "default"
    assert not (subos / active / "bin" / "nnn").exists()
    registry = json.loads((subos / active / ".xlings.json").read_text(encoding="utf-8"))
    assert "nnn" not in (registry.get("workspace") or {})
    _xlings("config", "--remove-xpkg", PACKAGE)
