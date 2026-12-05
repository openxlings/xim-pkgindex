"""Official jnv payload, isolated routing, and a real embedded-jaq terminal smoke."""
import errno
import json
import os
from pathlib import Path
import re
import shutil
import signal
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

PKG_FILE = "pkgs/j/jnv.lua"
VERSION = "0.7.1"
TEST_VERSION = os.environ.get("XLINGS_TEST_VERSION", VERSION)
ROOT = Path(__file__).resolve().parents[2]


class TestStatic:
    @pytest.mark.static
    def test_metadata(self):
        meta = parse_xpkg(PKG_FILE)
        for check in (assert_required_fields, assert_valid_spec, assert_valid_type,
                      assert_config_registers_package_name, assert_valid_xvm_node_kinds):
            check(meta)
        assert meta.spec == "2"
        assert meta.programs == ["jnv"]
        assert set(meta.platforms) == {"linux", "macosx", "windows"}
        assert_no_typos(PKG_FILE)

    @pytest.mark.static
    def test_resource_matrix(self):
        lua = shutil.which("lua5.4") or shutil.which("lua")
        if not lua:
            pytest.skip("Lua is needed to inspect resource tables")
        subprocess.run([lua, "-", str(ROOT / PKG_FILE)], input='''
import = function() end
dofile(arg[1])
local auto = package.extensions.autoupdate
assert(auto.source == "https://github.com/ynqa/jnv/releases")
assert(auto.verify == "sha256-sidecar")
local count = 0
for platform, archs in pairs({linux={"x86_64", "aarch64"}, macosx={"x86_64", "aarch64"}, windows={"x86_64"}}) do
    local p = package.xpm[platform]
    assert(p.latest.ref == "0.7.1")
    for _, arch in ipairs(archs) do
        local entry = p["0.7.1"][arch]
        assert(#entry.sha256 == 64 and entry.sha256:match("^%x+$"))
        assert(entry.url == auto.resources.GLOBAL.url[platform][arch]:gsub("%${tag}", "v0.7.1"))
        count = count + 1
    end
end
assert(count == 5)
assert(package.xpm.windows["0.7.1"].aarch64 == nil)
''', text=True, capture_output=True, check=True, timeout=10)


class TestIsolation:
    @pytest.mark.isolation
    def test_subos_compliance(self):
        for check in (assert_no_exec_xvm, assert_no_bashrc_modification,
                      assert_no_direct_path_modification, assert_uses_new_api,
                      assert_no_direct_pkg_manager):
            check(PKG_FILE)
        source = (ROOT / PKG_FILE).read_text()
        assert not re.search(r"\b(?:path\.|os\.host\(|os\.arch\(|raise\()", source)
        assert set(parse_xpkg(PKG_FILE).imports) <= {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.xvm",
            "xim.pkgindex.payload", "xim.pkgindex.selfcontain",
        }


class TestIndex:
    @pytest.mark.index
    def test_register(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test("jnv", TEST_VERSION))


@pytest.fixture
def binary():
    suffix = ".exe" if os.name == "nt" else ""
    home = Path(xlings_home())
    subos = os.environ.get("XLINGS_TEST_SUBOS")
    for subos in ((subos,) if subos else ("current", "default")):
        candidate = home / "subos" / subos / "bin" / ("jnv" + suffix)
        if candidate.exists():
            return str(candidate)
    pytest.fail("jnv shim is missing from the test home")


class TestVerify:
    @pytest.mark.verify
    def test_version_and_help(self, binary):
        result = subprocess.run([binary, "--version"], text=True, capture_output=True,
                                check=True, timeout=10)
        assert result.stdout.strip() == "jnv " + TEST_VERSION
        result = subprocess.run([binary, "--help"], text=True, capture_output=True,
                                check=True, timeout=10)
        assert "--default-filter" in result.stdout
        assert "--write-to-stdout" in result.stdout

    @pytest.mark.verify
    @pytest.mark.skipif(os.name == "nt", reason="POSIX PTY smoke; Windows verifies version/help")
    def test_embedded_jaq_filter(self, binary, tmp_path):
        import fcntl
        import pty
        import select
        import struct
        import termios

        data = tmp_path / "input.json"
        data.write_text(json.dumps({"records": [{"value": 19}, {"value": 23}]}))
        master, slave = pty.openpty()
        fcntl.ioctl(slave, termios.TIOCSWINSZ, struct.pack("HHHH", 30, 100, 0, 0))

        def terminal_session():
            os.setsid()
            fcntl.ioctl(0, termios.TIOCSCTTY, 0)

        env = dict(os.environ, TERM="xterm-256color")
        process = subprocess.Popen(
            [binary, "--config", str(tmp_path / "config.toml"),
             "--default-filter", "[.records[].value] | add", str(data)],
            stdin=slave, stdout=slave, stderr=slave, env=env,
            preexec_fn=terminal_session,
        )
        os.close(slave)
        output = bytearray()
        text = b""
        try:
            deadline = time.monotonic() + 8
            while time.monotonic() < deadline:
                if select.select([master], [], [], 0.1)[0]:
                    try:
                        chunk = os.read(master, 65536)
                    except OSError as error:
                        if error.errno != errno.EIO:
                            raise
                        break
                    if not chunk:
                        break
                    output.extend(chunk)
                    # Answer the terminal cursor-position query used by the renderer.
                    if b"\x1b[6n" in chunk:
                        os.write(master, b"\x1b[1;1R")
                    text = re.sub(rb"\x1b\[[0-?]*[ -/]*[@-~]", b"", output)
                    if b"42" in text:
                        break
                if process.poll() is not None:
                    break
            assert b"42" in text, output.decode(errors="replace")
            os.write(master, b"\x03")
            # The terminal must keep consuming redraw/cleanup output while the
            # program exits; a full PTY buffer otherwise blocks macOS shutdown.
            deadline = time.monotonic() + 5
            while process.poll() is None and time.monotonic() < deadline:
                if select.select([master], [], [], 0.1)[0]:
                    try:
                        chunk = os.read(master, 65536)
                    except OSError as error:
                        if error.errno != errno.EIO:
                            raise
                        break
                    output.extend(chunk)
                    if b"\x1b[6n" in chunk:
                        os.write(master, b"\x1b[1;1R")
            assert process.wait(timeout=1) == 0, output.decode(errors="replace")
        finally:
            if process.poll() is None:
                os.killpg(process.pid, signal.SIGKILL)
                process.wait(timeout=3)
            os.close(master)
