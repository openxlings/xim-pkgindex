"""Amp's sparse upstream matrix and real terminal editing of a fixture."""
import errno
import os
from pathlib import Path
import platform
import re
import select
import shutil
import signal
import subprocess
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

PKG_FILE = "pkgs/a/amp.lua"
REPO = Path(__file__).resolve().parents[2]
VERSION = "0.7.1"
SUPPORTED = ((platform.system(), platform.machine().lower()) in {
    ("Linux", "x86_64"), ("Darwin", "arm64"), ("Darwin", "aarch64"),
})


def _xlings(*args):
    binary = Path(xlings_home()) / "bin" / "xlings"
    command = str(binary) if binary.is_file() else shutil.which("xlings")
    assert command, "xlings is required"
    result = subprocess.run([command, *args], capture_output=True, text=True, timeout=180)
    output = result.stdout + result.stderr
    assert result.returncode == 0 and "[error]" not in output.lower(), output
    return output


def _lua(script):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    assert lua, "Lua is required to evaluate the recipe"
    subprocess.run([lua, "-", PKG_FILE], input=script, text=True,
                   capture_output=True, check=True, cwd=REPO)


class TestStatic:
    @pytest.mark.static
    def test_metadata(self):
        meta = parse_xpkg(PKG_FILE)
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert meta.spec == "2"
        assert_valid_type(meta)
        assert_no_typos(PKG_FILE)
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)

    @pytest.mark.static
    def test_only_published_targets(self):
        _lua(r'''
import = function() end
dofile(arg[1])
assert(package.xpm.windows == nil)
local expected = {linux = "x86_64", macosx = "aarch64"}
for plat, arch in pairs(expected) do
    local p = package.xpm[plat]
    assert(p.latest.ref == "0.7.1")
    local count = 0
    for a, resource in pairs(p["0.7.1"]) do
        assert(a == arch)
        assert(#resource.sha256 == 64 and resource.sha256:match("^%x+$"))
        assert(resource.url:find("https://github.com/jmacdonald/amp/releases/download/0.7.1/amp-", 1, true) == 1)
        count = count + 1
    end
    assert(count == 1)
end
''')

    @pytest.mark.static
    def test_missing_binary_is_not_installed(self):
        _lua(r'''
import = function() end
payload = assert(loadfile("libs/payload.lua"))()
dofile(arg[1])
local files = {}
pkginfo = {install_dir = function() return "/amp test" end,
           install_file = function() return "/cache/amp-target" end,
           version = function() return "0.7.1" end,
           name = function() return "amp" end}
os.isfile = function(p) return files[p] == true end
os.mkdir = function(p) assert(p == "/amp test") end
os.tryrm = function(p) assert(p == "/amp test") end
os.cp = function(src, dst)
    assert(src == "/cache/amp-target" and dst == "/amp test/amp")
    files[dst] = true
end
shell = {exec = function(argv)
    assert(table.concat(argv, "|") == "chmod|+x|/amp test/amp")
end}
assert(installed() == nil)
assert(install())
assert(installed() == "0.7.1")
files["/amp test/amp"] = nil
os.cp = function() end
local ok, err = pcall(install)
assert(not ok and tostring(err):find("amp", 1, true))
''')


class TestIsolation:
    @pytest.mark.isolation
    def test_hooks_are_isolated(self):
        for assertion in (assert_no_exec_xvm, assert_no_bashrc_modification,
                          assert_no_direct_path_modification, assert_uses_new_api,
                          assert_no_direct_pkg_manager):
            assertion(PKG_FILE)
        src = (REPO / PKG_FILE).read_text()
        assert set(re.findall(r'import\("([^"]+)"\)', src)) <= {
            "xim.libxpkg.pkginfo", "xim.libxpkg.xvm",
            "xim.pkgindex.payload", "xim.pkgindex.shell",
        }
        assert not re.search(r'\b(?:path\.|is_host\(|os\.host\(|raise\()', src)


class TestIndex:
    @pytest.mark.index
    def test_register(self):
        _xlings("config", "--add-xpkg", str(REPO / PKG_FILE), "--agent")


@pytest.mark.skipif(not SUPPORTED, reason="Upstream publishes only Linux x86_64 and macOS aarch64")
class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        _xlings("install", under_test("amp", os.environ.get("XLINGS_TEST_VERSION", VERSION)),
                "--yes", "--agent")


@pytest.mark.skipif(not SUPPORTED, reason="Upstream publishes only Linux x86_64 and macOS aarch64")
class TestVerify:
    @pytest.mark.verify
    def test_terminal_edit_save_and_exit(self, tmp_path, monkeypatch):
        # stdlib PTYs work on both published platforms; no pexpect dependency.
        import fcntl
        import pty
        import struct
        import termios

        version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        local_recipe = Path(xlings_home()) / "data/xim-pkgindex-local/pkgs/a/amp.lua"
        namespace = "local" if local_recipe.is_file() else "xim"
        binary = Path(xlings_home()) / "data/xpkgs" / f"{namespace}-x-amp" / version / "amp"
        assert binary.is_file(), f"Missing installed amp binary: {binary}"
        subos = os.environ.get("XLINGS_TEST_SUBOS", "current")
        if subos == "current" and not (Path(xlings_home()) / "subos/current").is_dir():
            subos = "default"
        monkeypatch.setenv("XLINGS_TEST_SUBOS", subos)
        assert_xvm_registered("amp")

        target = tmp_path / "edit fixture.txt"
        target.write_text("original\n", encoding="utf-8")
        home = tmp_path / "home"
        home.mkdir()
        env = dict(os.environ, HOME=str(home), XDG_CONFIG_HOME=str(home / ".config"),
                   TERM="xterm-256color")
        # Amp recursively indexes its working tree, so the fixture dir is isolated.
        pid, master = pty.fork()
        if pid == 0:
            os.chdir(tmp_path)
            fcntl.ioctl(0, termios.TIOCSWINSZ, struct.pack("HHHH", 24, 80, 0, 0))
            os.execve(str(binary), [str(binary), str(target)], env)
        transcript = bytearray()
        status = None

        def drain_until(predicate, seconds=10):
            nonlocal status
            deadline = time.monotonic() + seconds
            while time.monotonic() < deadline:
                if predicate():
                    return
                if select.select([master], [], [], 0.05)[0]:
                    try:
                        chunk = os.read(master, 65536)
                    except OSError as exc:
                        if exc.errno != errno.EIO:
                            raise
                        chunk = b""
                    transcript.extend(chunk)
                done, result = os.waitpid(pid, os.WNOHANG)
                if done:
                    status = result
                    assert predicate(), transcript.decode(errors="replace")
                    return
            pytest.fail("Amp terminal operation timed out: " + transcript.decode(errors="replace"))

        try:
            drain_until(lambda: b"original" in transcript)
            os.write(master, b"i")
            drain_until(lambda: b"INSERT" in transcript)
            os.write(master, b"saved-")
            # Escape is read separately from the next command by termion.
            time.sleep(0.2)
            os.write(master, b"\x1b")
            time.sleep(0.2)
            os.write(master, b"s")
            drain_until(lambda: target.read_text(encoding="utf-8") == "saved-original\n")
            os.write(master, b"Q")
            drain_until(lambda: status is not None)
            assert os.waitstatus_to_exitcode(status) == 0, transcript.decode(errors="replace")
            assert target.read_text(encoding="utf-8") == "saved-original\n"
        finally:
            if status is None:
                os.kill(pid, signal.SIGKILL)
                os.waitpid(pid, 0)
            os.close(master)
