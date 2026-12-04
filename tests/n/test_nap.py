"""Nap's metadata, isolation, snippet round trip, and real terminal UI."""
import json
import os
from pathlib import Path
import re
import select
import shutil
import struct
import subprocess
import signal
import time
if os.name != "nt":
    import fcntl
    import pty
    import termios


import pytest

from tests.lib.assertions import (
    assert_config_registers_package_name,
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
    assert_xvm_registered,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "nap"
PKG_FILE = "pkgs/n/nap.lua"
REPO = Path(__file__).resolve().parents[2]
pytestmark = pytest.mark.skipif(os.name == "nt", reason="Upstream has no Windows binaries")


def _xlings(*args):
    binary = Path(xlings_home()) / "bin" / "xlings"
    command = str(binary) if binary.is_file() else shutil.which("xlings")
    assert command, "xlings is required"
    result = subprocess.run(
        [command, *args], capture_output=True, text=True, timeout=180,
    )
    output = result.stdout + result.stderr
    assert result.returncode == 0 and "[error]" not in output.lower(), output
    return output


def _shim():
    base = Path(xlings_home()) / "subos"
    subos = os.environ.get("XLINGS_TEST_SUBOS", "current")
    bindir = base / subos / "bin"
    if not bindir.is_dir() and subos == "current":
        bindir = base / "default" / "bin"
    binary = bindir / "nap"
    assert binary.is_file(), f"Missing nap shim: {binary}"
    return str(binary)


def _environment(tmp_path):
    env = os.environ.copy()
    # v0.1.1 uses XDG_DATA_HOME by default, not the current README's ~/.nap.
    # Override every writable location, including NAP_HOME inherited by a user.
    for key, directory in {
        "HOME": "home", "XDG_CONFIG_HOME": "config", "XDG_DATA_HOME": "data",
        "XDG_CACHE_HOME": "cache", "NAP_HOME": "snippets",
    }.items():
        target = tmp_path / directory
        target.mkdir()
        env[key] = str(target)
    env.update(NAP_FILE="snippets.json", TERM="xterm-256color")
    return env


def _nap(env, *args, content=""):
    result = subprocess.run(
        [_shim(), *args], input=content, capture_output=True, text=True,
        env=env, timeout=10,
    )
    assert result.returncode == 0, result.stdout + result.stderr
    assert "unable" not in (result.stdout + result.stderr).lower()
    return result.stdout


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
        assert set(meta.platforms) == {"linux", "macosx"}
        assert meta.programs == ["nap"]
        source = meta.raw_content
        for checksum in (
            "6d9ded2bfadee19a41a085c8f6cb5890efe9feaa52d0c58cba5e85635360f781",
            "da7e73bcf6c898923c98d3a8b400ef1fbb17ebfe856dbab2f331eb2bfbed7ba7",
            "e2b371b4e486c8692c46da74631ddfddc3f58b50c8c93759432730ace5728ff6",
            "052575114be1b4aef4a9b2e4d58b95c0d2d0e4c8923bfdd39fdb76a3f1891dcf",
        ):
            assert checksum in source
        assert "ci = { mirror = true }" in source
        assert "https://github.com/maaslalani/nap/releases/download/v${version}/nap_${version}_linux_${arch_alias}.tar.gz" in source
        assert "https://github.com/maaslalani/nap/releases/download/v${version}/nap_${version}_darwin_${arch_alias}.tar.gz" in source
        assert "windows =" not in source


class TestIsolation:
    @pytest.mark.isolation
    def test_isolation(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        src = (REPO / PKG_FILE).read_text()
        assert set(re.findall(r'import\("([^"]+)"\)', src)) <= {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.xvm",
            "xim.pkgindex.payload", "xim.pkgindex.shell",
        }
        assert not re.search(r'\b(?:path\.|is_host\(|os\.host\(|raise\()', src)


class TestIndex:
    @pytest.mark.index
    def test_register(self):
        _xlings("config", "--add-xpkg", str(REPO / PKG_FILE), "--agent")


@pytest.mark.skipif(os.name == "nt", reason="Upstream has no Windows binaries")
class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        _xlings("install", under_test(PKG), "--yes", "--agent")
        _shim()


@pytest.mark.skipif(os.name == "nt", reason="Upstream has no Windows binaries")
class TestVerify:
    @pytest.mark.verify
    def test_registered(self, monkeypatch):
        if not os.environ.get("XLINGS_TEST_SUBOS"):
            monkeypatch.setenv("XLINGS_TEST_SUBOS", "current")
        assert_xvm_registered(PKG)

    @pytest.mark.verify
    def test_snippet_round_trip(self, tmp_path):
        env = _environment(tmp_path)
        content = 'print("isolated nap snippet")\n'
        _nap(env, "Checks/Roundtrip.py", content=content)
        assert "Checks/Roundtrip.py" in _nap(env, "list").splitlines()
        assert _nap(env, "Checks/Roundtrip.py") == content
        database = json.loads((Path(env["NAP_HOME"]) / env["NAP_FILE"]).read_text())
        saved = next(s for s in database if s["title"] == "Roundtrip")
        assert saved["folder"] == "Checks" and saved["language"] == "py"
        assert (Path(env["NAP_HOME"]) / saved["file"]).read_text() == content

    @pytest.mark.verify
    def test_terminal_ui(self, tmp_path):
        env = _environment(tmp_path)
        _nap(env, "Checks/Terminal.py", content='print("terminal snippet")\n')
        master, slave = pty.openpty()
        fcntl.ioctl(slave, termios.TIOCSWINSZ, struct.pack("HHHH", 30, 120, 0, 0))
        process = subprocess.Popen(
            [_shim()], stdin=slave, stdout=slave, stderr=slave, env=env,
        )
        os.close(slave)
        output = bytearray()
        try:
            deadline = time.monotonic() + 8
            while time.monotonic() < deadline:
                if select.select([master], [], [], 0.1)[0]:
                    try:
                        output.extend(os.read(master, 65536))
                    except OSError:
                        break
                if b"Folders" in output and b"Terminal" in output:
                    break
            screen = output.decode("utf-8", errors="replace")
            assert "Folders" in screen and "Terminal" in screen, screen
            assert "terminal snippet" in screen, screen
            os.write(master, b"q")
            try:
                return_code = process.wait(timeout=1)
            except subprocess.TimeoutExpired:
                # Avoid leaving Bubble Tea's event loop behind on runners where
                # the PTY does not deliver its quit key as expected.
                process.send_signal(signal.SIGINT)
                return_code = process.wait(timeout=5)
            assert return_code in (0, -signal.SIGINT), screen
            assert _nap(env, "Checks/Terminal.py") == 'print("terminal snippet")\n'
        finally:
            if process.poll() is None:
                process.kill()
                process.wait(timeout=5)
            os.close(master)
