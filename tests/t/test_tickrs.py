"""tickrs metadata, isolation, configuration validation and offline terminal input."""
import os
from pathlib import Path
import re
import shutil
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

PKG_FILE = "pkgs/t/tickrs.lua"
ROOT = Path(__file__).resolve().parents[2]
VERSION = "0.15.0"


def xlings(*args):
    suffix = ".exe" if os.name == "nt" else ""
    executable = Path(xlings_home()) / "bin" / ("xlings" + suffix)
    command = str(executable) if executable.is_file() else shutil.which("xlings")
    assert command, "xlings is required"
    result = subprocess.run([command, *args], capture_output=True, text=True,
                            encoding="utf-8", errors="replace", timeout=240)
    output = result.stdout + result.stderr
    assert result.returncode == 0 and "[error]" not in output.lower(), output
    return output


def shim():
    suffix = ".exe" if os.name == "nt" else ""
    base = Path(xlings_home()) / "subos"
    subos = os.environ.get("XLINGS_TEST_SUBOS", "current")
    bindir = base / subos / "bin"
    if subos == "current" and not bindir.is_dir():
        bindir = base / "default" / "bin"
    executable = bindir / ("tickrs" + suffix)
    assert executable.is_file(), f"missing shim: {executable}"
    return str(executable)


def isolated_config(tmp_path, content):
    env = os.environ.copy()
    env.update(HOME=str(tmp_path), USERPROFILE=str(tmp_path),
               XDG_CONFIG_HOME=str(tmp_path / "config"),
               APPDATA=str(tmp_path / "config"), TERM="xterm-256color",
               HTTP_PROXY="http://127.0.0.1:1", HTTPS_PROXY="http://127.0.0.1:1",
               ALL_PROXY="http://127.0.0.1:1", NO_PROXY="",
               http_proxy="http://127.0.0.1:1", https_proxy="http://127.0.0.1:1",
               all_proxy="http://127.0.0.1:1", no_proxy="")
    # dirs-next uses the native config directory, not XDG on macOS.
    import sys
    config = tmp_path / ("Library/Application Support" if sys.platform == "darwin" else "config")
    (config / "tickrs").mkdir(parents=True)
    (config / "tickrs/config.yml").write_text(content, encoding="utf-8")
    return env


class TestStatic:
    @pytest.mark.static
    def test_metadata(self):
        meta = parse_xpkg(PKG_FILE)
        for check in (assert_required_fields, assert_valid_spec, assert_valid_type,
                      assert_config_registers_package_name, assert_valid_xvm_node_kinds):
            check(meta)
        assert meta.spec == "2"
        assert_no_typos(PKG_FILE)

    @pytest.mark.static
    def test_release_matrix(self):
        lua = shutil.which("lua5.4") or shutil.which("lua")
        assert lua, "Lua is required"
        script = r'''
import = function() end
dofile(arg[1])
local expected = {linux = {x86_64=true,aarch64=true}, macosx={x86_64=true}, windows={x86_64=true}}
for platform, archs in pairs(expected) do
    local p = package.xpm[platform]
    assert(p.latest.ref == "0.15.0")
    for arch, hash in pairs(p["0.15.0"].sha256) do
        assert(archs[arch] and #hash == 64 and hash:match("^%x+$"))
        archs[arch] = nil
        local url = package.extensions.autoupdate.resources.GLOBAL.url[platform][arch]
        assert(url:gsub("%${tag}", "v0.15.0") == p.source:gsub("%${version}", "0.15.0"):gsub("%${arch}", arch))
    end
    assert(next(archs) == nil)
end
'''
        subprocess.run([lua, "-", PKG_FILE], input=script, text=True,
                       capture_output=True, check=True, cwd=ROOT)


class TestIsolation:
    @pytest.mark.isolation
    def test_hooks(self):
        for check in (assert_no_exec_xvm, assert_no_bashrc_modification,
                      assert_no_direct_path_modification, assert_uses_new_api,
                      assert_no_direct_pkg_manager):
            check(PKG_FILE)
        source = (ROOT / PKG_FILE).read_text()
        assert not re.search(r"\b(?:path\.|os\.host\(|is_host\(|raise\()", source)


class TestIndex:
    @pytest.mark.index
    def test_registration(self):
        xlings("config", "--add-xpkg", str(ROOT / PKG_FILE), "--agent")


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        xlings("install", under_test("tickrs", VERSION), "--yes", "--agent")
        assert Path(shim()).is_file()


class TestVerify:
    @pytest.mark.verify
    def test_version(self):
        result = subprocess.run([shim(), "--version"], capture_output=True, text=True,
                                stdin=subprocess.DEVNULL, timeout=15)
        assert result.returncode == 0, result.stderr
        assert VERSION in result.stdout

    @pytest.mark.verify
    def test_xvm(self, monkeypatch):
        if not os.environ.get("XLINGS_TEST_SUBOS"):
            monkeypatch.setenv("XLINGS_TEST_SUBOS", "default")
        assert_xvm_registered("tickrs")

    @pytest.mark.verify
    def test_invalid_chart_type(self, tmp_path):
        result = subprocess.run([shim(), "--chart-type", "invalid"], capture_output=True,
                                text=True, stdin=subprocess.DEVNULL, timeout=15,
                                env=isolated_config(tmp_path, "symbols: []\n"))
        assert result.returncode != 0
        assert "invalid" in result.stderr and "kagi" in result.stderr

    @pytest.mark.verify
    @pytest.mark.skipif(os.name == "nt", reason="dirs-next reads the Windows known folder, not APPDATA: "
                        "the invalid file is never found and the TUI would start and wait")
    def test_invalid_config(self, tmp_path):
        result = subprocess.run([shim()], capture_output=True, text=True,
                                stdin=subprocess.DEVNULL, timeout=15,
                                env=isolated_config(tmp_path, "symbols: [\n"))
        assert result.returncode == 1
        assert "Error parsing config file" in result.stdout

    @pytest.mark.verify
    @pytest.mark.skipif(os.name == "nt", reason="POSIX PTY; Windows config and CLI tested separately")
    def test_offline_tui_input(self, tmp_path):
        import errno
        import fcntl
        import pty
        import select
        import struct
        import termios
        env = isolated_config(tmp_path, "symbols: []\nchart_type: kagi\ntime_frame: 1W\n")
        master, slave = pty.openpty()
        fcntl.ioctl(slave, termios.TIOCSWINSZ, struct.pack("HHHH", 30, 100, 0, 0))
        process = subprocess.Popen([shim()], stdin=slave, stdout=slave, stderr=slave, env=env)
        os.close(slave)
        output = bytearray()

        def until(expected):
            deadline = time.monotonic() + 10
            while expected not in re.sub(rb"\x1b\[[0-?]*[ -/]*[@-~]", b"", output) and time.monotonic() < deadline:
                if select.select([master], [], [], 0.1)[0]:
                    try:
                        data = os.read(master, 65536)
                    except OSError as exc:
                        if exc.errno == errno.EIO:
                            break
                        raise
                    if not data:
                        break
                    output.extend(data)
            assert expected in re.sub(rb"\x1b\[[0-?]*[ -/]*[@-~]", b"", output), output.decode(errors="replace")

        try:
            until(b"AddTicker")
            # Edit, but do not submit a ticker: no quote lookup is necessary.
            os.write(master, b"TESTLOCAL")
            until(b"TESTLOCAL")
            os.write(master, b"\x03")
            assert process.wait(timeout=10) == 0, output.decode(errors="replace")
            assert b"panicked" not in output
        finally:
            if process.poll() is None:
                process.kill()
                process.wait(timeout=5)
            os.close(master)
