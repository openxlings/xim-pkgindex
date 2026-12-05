"""ali portable resources and a bounded, loopback-only interactive HTTP run."""
import os
import platform
import re
import select
import shutil
import signal
import struct
import subprocess
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

import pytest

from tests.lib.assertions import (
    assert_no_bashrc_modification,
    assert_no_direct_path_modification,
    assert_no_direct_pkg_manager,
    assert_no_exec_xvm,
    assert_required_fields,
    assert_uses_new_api,
    assert_valid_spec,
    assert_valid_type,
    assert_xim_add_succeeds,
)
from tests.lib.platform_utils import project_root, under_test
from tests.lib.xlings_client import XlingsClient
from tests.lib.xpkg_parser import parse_xpkg
from tests.lib.xvm_client import XvmClient

PKG = "ali"
PKG_FILE = "pkgs/a/ali.lua"
VERSION = "0.8.0"
ROOT = Path(project_root())
SUPPORTED = pytest.mark.skipif(
    platform.system() not in ("Linux", "Darwin", "Windows")
    or platform.machine().lower() not in ("x86_64", "amd64", "aarch64", "arm64")
    or (platform.system() == "Windows" and platform.machine().lower() in ("aarch64", "arm64")),
    reason="Official ali archives support Linux/macOS x86_64/aarch64 and Windows x86_64",
)


class TestStatic:
    @pytest.mark.static
    def test_metadata(self):
        meta = parse_xpkg(PKG_FILE)
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert meta.name == PKG
        assert meta.programs == [PKG]
        assert set(meta.platforms) == {"linux", "macosx", "windows"}
        assert meta.has_installed and meta.has_install and meta.has_config and meta.has_uninstall

    @pytest.mark.static
    def test_official_matrix_and_autoupdate(self):
        source = (ROOT / PKG_FILE).read_text(encoding="utf-8")
        resources, xpm = source.split("    xpm = {", 1)
        assert 'source = "https://github.com/nakabonne/ali/releases"' in resources
        assert resources.count("${tag}/ali_${version}_") == 5
        assert xpm.count('["latest"] = { ref = "0.8.0" }') == 3
        hashes = re.findall(r'(?:x86_64|aarch64) = "([0-9a-f]{64})"', xpm)
        assert len(hashes) == len(set(hashes)) == 5
        windows = xpm.split("        windows = {", 1)[1].split('\n}\n', 1)[0]
        assert 'x86_64 = "amd64"' in windows
        assert "aarch64" not in windows
        assert "windows_arm64" not in source
        assert 'payload.require(files)' in source
        assert 'payload.present(required_files())' in source


class TestIsolation:
    @pytest.mark.isolation
    def test_subos_registration_without_host_mutations(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)


@pytest.fixture(scope="module")
def isolated_home(tmp_path_factory):
    home = tmp_path_factory.mktemp("ali-xlings-home")
    executable = shutil.which("xlings")
    assert executable, "xlings is required for native package verification"
    suffix = ".exe" if os.name == "nt" else ""
    (home / "bin").mkdir()
    shutil.copy2(executable, home / "bin" / ("xlings" + suffix))
    bindir = home / "subos" / "default" / "bin"
    with pytest.MonkeyPatch.context() as patch:
        for key in list(os.environ):
            if key.startswith(("XLINGS_", "XVM_", "XIM_")):
                patch.delenv(key)
        patch.setenv("XLINGS_HOME", str(home))
        patch.setenv("XLINGS_TEST_SUBOS", "default")
        patch.setenv("XLINGS_ACTIVE_SUBOS", "default")
        patch.setenv("XLINGS_BIN", str(bindir))
        patch.setenv("XLINGS_SUBOS_LIB", str(bindir.parent / "lib"))
        patch.setenv("XLINGS_SUBOS_LIBS", str(bindir.parent / "lib"))
        patch.setenv("PATH", str(home / "bin") + os.pathsep + os.environ["PATH"])
        for variable, directory in (
            ("HOME", "home"), ("USERPROFILE", "home"), ("XDG_CONFIG_HOME", "config"),
            ("XDG_CACHE_HOME", "cache"), ("XDG_DATA_HOME", "data-home"), ("XDG_STATE_HOME", "state"),
        ):
            (home / directory).mkdir(exist_ok=True)
            patch.setenv(variable, str(home / directory))
        result = subprocess.run(
            ["xlings", "self", "init"], capture_output=True, text=True, timeout=30,
        )
        assert result.returncode == 0, result.stdout + result.stderr
        for index in ("xim-pkgindex", "xim-pkgindex-local"):
            shutil.copytree(ROOT / "libs", home / "data" / index / "libs", dirs_exist_ok=True)
        assert_xim_add_succeeds(PKG_FILE)
        yield home


@SUPPORTED
class TestIndex:
    @pytest.mark.index
    def test_register_and_search(self, isolated_home):
        result = subprocess.run(
            ["xlings", "search", under_test(PKG), "--agent"],
            capture_output=True, text=True, timeout=45,
        )
        assert result.returncode == 0, result.stdout + result.stderr
        assert PKG in result.stdout


@pytest.fixture(scope="module")
def installed_ali(isolated_home):
    target = under_test(PKG, VERSION)
    ok, output = XlingsClient.install(target, timeout=360)
    assert ok, output[-2000:]
    suffix = ".exe" if os.name == "nt" else ""
    binary = isolated_home / "subos" / "default" / "bin" / (PKG + suffix)
    package_dir = isolated_home / "data" / "xpkgs" / (target.split(":", 1)[0] + "-x-ali") / VERSION
    try:
        assert binary.is_file(), f"Missing xvm shim: {binary}\n{output[-2000:]}"
        assert binary.resolve().is_relative_to(isolated_home), "Shim escapes the isolated home"
        assert XvmClient.is_registered(PKG)
        for filename in (PKG + suffix, "LICENSE", "README.md"):
            assert (package_dir / filename).is_file(), f"Missing payload: {filename}"
        yield binary
    finally:
        ok, output = XlingsClient.remove(target, timeout=120)
        assert ok, output[-2000:]
        assert not package_dir.exists(), "Uninstall left the payload"
        assert not binary.exists() and not binary.is_symlink(), "Uninstall left the shim"
        assert not XvmClient.is_registered(PKG), "Uninstall left the xvm registration"


@SUPPORTED
class TestLifecycle:
    @pytest.mark.lifecycle
    def test_installed_version(self, installed_ali):
        result = subprocess.run([str(installed_ali), "--version"], capture_output=True, text=True, timeout=10)
        assert result.returncode == 0, result.stdout + result.stderr
        assert "version=" + VERSION in result.stdout + result.stderr


@SUPPORTED
class TestVerify:
    @pytest.mark.verify
    def test_invalid_method_is_rejected_before_network_or_ui(self, installed_ali):
        result = subprocess.run(
            [str(installed_ali), "--method=NOT_AN_HTTP_METHOD", "http://127.0.0.1:1"],
            capture_output=True, text=True, timeout=10,
        )
        assert result.returncode == 1
        assert "isn't an HTTP request method" in result.stdout + result.stderr

    @pytest.mark.verify
    @pytest.mark.skipif(os.name == "nt", reason="Interactive Windows UI needs a real console; POSIX uses a PTY")
    def test_bounded_loopback_http_run_in_pty(self, installed_ali):
        import fcntl
        import pty
        import termios

        requests = []

        class Handler(BaseHTTPRequestHandler):
            def do_POST(self):
                body = self.rfile.read(int(self.headers.get("Content-Length", "0")))
                requests.append((self.path, self.headers.get("X-Ali-Test"), body))
                self.send_response(200)
                self.send_header("Content-Length", "2")
                self.end_headers()
                self.wfile.write(b"ok")

            def log_message(self, *_args):
                pass

        server = ThreadingHTTPServer(("127.0.0.1", 0), Handler)
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        pid, master = pty.fork()
        if pid == 0:
            env = dict(os.environ, TERM="xterm-256color")
            os.execve(str(installed_ali), [
                str(installed_ali), "--duration=1s", "--rate=2", "--workers=1", "--max-workers=1",
                "--timeout=500ms", "--method=POST", "--body=ali-loopback", "--header=X-Ali-Test: local",
                f"http://127.0.0.1:{server.server_port}/smoke",
            ], env)
        thread.start()
        transcript = bytearray()
        status = None
        started = None
        quit_sent = False
        deadline = time.monotonic() + 8
        try:
            fcntl.ioctl(master, termios.TIOCSWINSZ, struct.pack("HHHH", 50, 180, 0, 0))
            while time.monotonic() < deadline:
                if select.select([master], [], [], 0.05)[0]:
                    try:
                        chunk = os.read(master, 65536)
                    except OSError:
                        chunk = b""
                    transcript.extend(chunk)
                if started is None and b"Parameters" in transcript:
                    os.write(master, b"\r")  # The real UI requires Enter to start.
                    started = time.monotonic()
                if started is not None and not quit_sent and time.monotonic() - started >= 2:
                    os.write(master, b"q")
                    quit_sent = True
                exited, child_status = os.waitpid(pid, os.WNOHANG)
                if exited:
                    status = child_status
                    break
            assert status is not None, "ali did not exit after q: " + transcript.decode(errors="replace")[-2000:]
            assert os.waitstatus_to_exitcode(status) == 0, transcript.decode(errors="replace")[-2000:]
            assert started is not None and quit_sent, "Interactive UI was not exercised"
            assert 1 <= len(requests) <= 3, requests
            assert all(request == ("/smoke", "local", b"ali-loopback") for request in requests)
        finally:
            if status is None:
                os.kill(pid, signal.SIGTERM)
                os.waitpid(pid, 0)
            os.close(master)
            server.shutdown()
            server.server_close()
            thread.join(timeout=2)
