"""Plain tuios releases: portable installation and an isolated, real terminal pane."""
import json
import os
from pathlib import Path
import shutil
import signal
import subprocess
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
from tests.lib.xlings_client import place_client
from tests.lib.xpkg_parser import parse_xpkg

ROOT = Path(__file__).resolve().parents[2]
PKG_FILE = "pkgs/t/tuios.lua"
VERSION = "0.13.3"


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_metadata(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_valid_xvm_node_kinds(meta)
        assert_no_typos(PKG_FILE)
        assert meta.name == "tuios"
        assert meta.spec == "2"
        assert meta.programs == ["tuios"]
        assert set(meta.platforms) == {"linux", "macosx", "windows"}
        assert meta.has_installed and meta.has_install and meta.has_config and meta.has_uninstall
        assert meta.has_xvm_enable


class TestIsolation:
    @pytest.mark.isolation
    def test_portable_hooks(self, meta):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        allowed = {"xim.pkgindex.payload", "xim.pkgindex.winpath"}
        assert all(name.startswith("xim.libxpkg.") or name in allowed for name in meta.imports)


def _run(argv, env, timeout=180):
    result = subprocess.run([str(arg) for arg in argv], cwd=ROOT, env=env,
                            capture_output=True, text=True, timeout=timeout)
    assert result.returncode == 0, result.stdout + result.stderr
    assert "[error]" not in result.stdout.lower(), result.stdout + result.stderr
    return result


@pytest.fixture(scope="module")
def sandbox(tmp_path_factory):
    manager = shutil.which("xlings")
    assert manager, "xlings is required for index/lifecycle/verify tests"
    root = tmp_path_factory.mktemp("tuios-isolated")
    home, xhome = root / "home", root / "xlings"
    home.mkdir()
    (xhome / "bin").mkdir(parents=True)
    executable = xhome / "bin" / ("xlings.exe" if os.name == "nt" else "xlings")
    place_client(executable.parent.parent)
    bindir = xhome / "subos/default/bin"
    env = {
        **os.environ, "HOME": str(home), "USERPROFILE": str(home),
        "APPDATA": str(root / "appdata"), "LOCALAPPDATA": str(root / "localappdata"),
        "XLINGS_HOME": str(xhome), "XLINGS_ACTIVE_SUBOS": "default",
        "XLINGS_BIN": str(bindir), "XLINGS_SUBOS_LIBS": str(bindir.parent / "lib"),
        "XLINGS_SUBOS_LIB": str(bindir.parent / "lib"),
        "XDG_CONFIG_HOME": str(root / "config"), "XDG_CACHE_HOME": str(root / "cache"),
        "XDG_DATA_HOME": str(root / "data"), "XDG_STATE_HOME": str(root / "state"),
        "XDG_RUNTIME_DIR": str(root / "runtime"), "ENV": os.devnull, "BASH_ENV": os.devnull,
        "PATH": str(bindir) + os.pathsep + os.environ["PATH"],
    }
    Path(env["XDG_RUNTIME_DIR"]).mkdir(mode=0o700)
    try:
        _run([executable, "self", "init", "--agent"], env)
        _run([executable, "config", "--mirror", "GLOBAL", "--agent"], env)
        # self init seeds the released index; register this new recipe only in local.
        index = xhome / "data/xim-pkgindex"
        shutil.copytree(ROOT / "libs", index / "libs", dirs_exist_ok=True)
        # The client refuses an overlay byte-identical to a recipe the synced
        # index already ships (`xim.overlay_identical`, measured 2026-12-09:
        # this recipe is in the released index, so the old call registered
        # nothing and this test failed on a clean main too). An overlay exists
        # to add something, so the copy does.
        overlay = root / "tuios-local.lua"
        overlay.write_text((ROOT / PKG_FILE).read_text(encoding="utf-8")
                           + "\n-- local overlay: the same package plus nothing, for the index test.\n",
                           encoding="utf-8")
        _run([executable, "config", "--add-xpkg", overlay, "--agent"], env)
        shutil.copytree(ROOT / "libs", xhome / "data/xim-pkgindex-local/libs", dirs_exist_ok=True)
        if archives := os.environ.get("XLINGS_TEST_ARCHIVES"):
            runtime = xhome / "data/runtimedir"
            runtime.mkdir(parents=True, exist_ok=True)
            for source in Path(archives).glob(f"tuios_{VERSION}_*.tar.gz"):
                shutil.copy2(source, runtime / source.name)
        yield executable, env, bindir
    finally:
        shutil.rmtree(root)


@pytest.fixture(scope="module")
def installed(sandbox):
    executable, env, bindir = sandbox
    version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
    binary = bindir / ("tuios.exe" if os.name == "nt" else "tuios")
    store = Path(env["XLINGS_HOME"]) / "data/xpkgs"
    try:
        _run([executable, "install", f"local:tuios@{version}", "--subos", "default", "-u", "--yes", "--agent"], env)
        assert binary.is_file(), "installation did not create the tuios shim"
        payloads = list(store.glob(f"*-x-tuios/{version}"))
        assert len(payloads) == 1
        for name in (binary.name, "LICENSE", "README.md", "licenses/sketch/LICENSE", "licenses/sketch/NOTICE"):
            assert (payloads[0] / name).is_file(), name
        assert version in _run([payloads[0] / binary.name, "--version"], env).stdout
        yield binary, env
    finally:
        _run([executable, "remove", "local:tuios", "--subos", "default", "--yes", "--agent"], env)
        assert not binary.exists(), "uninstall left the tuios shim"
        assert not list(store.glob(f"*-x-tuios/{version}/tuios*")), "uninstall left the payload"
        registry = Path(env["XLINGS_HOME"]) / "subos/default/.xlings.json"
        if registry.is_file():
            assert "tuios" not in (json.loads(registry.read_text()).get("workspace") or {})


class TestIndex:
    @pytest.mark.index
    def test_registration_and_search(self, sandbox):
        executable, env, _ = sandbox
        assert "local:tuios" in _run([executable, "search", "tuios", "--agent"], env).stdout


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install_is_idempotent(self, installed, sandbox):
        binary, env = installed
        executable, _, _ = sandbox
        version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        assert os.access(binary, os.X_OK)
        output = _run([executable, "install", f"local:tuios@{version}", "--subos", "default", "--yes", "--agent"], env).stdout
        assert "already installed" in output.lower()
        assert "tuios" in _run([executable, "list", "tuios", "--agent"], env).stdout


class TestVerify:
    @pytest.mark.verify
    def test_shim_version_and_help(self, installed):
        binary, env = installed
        output = _run([binary, "--version"], env).stdout
        assert os.environ.get("XLINGS_TEST_VERSION", VERSION) in output
        assert "pure-Go backend" in output
        help_text = _run([binary, "--help"], env).stdout
        assert "--standalone" in help_text
        assert "keybinds" in help_text

    @pytest.mark.verify
    @pytest.mark.skipif(os.name == "nt", reason="Python stdlib PTY support is POSIX-only")
    def test_native_terminal_pane(self, installed, tmp_path):
        import fcntl
        import pty
        import select
        import struct
        import termios

        binary, inherited = installed
        # A separate app home prevents command tests or other packages influencing the TUI.
        env = {**inherited, "HOME": str(tmp_path), "SHELL": "/bin/sh",
               "TERM": "xterm-256color", "COLORTERM": "truecolor", "TUIOS_NO_DAEMON": "1"}
        for key in ("XDG_CONFIG_HOME", "XDG_CACHE_HOME", "XDG_DATA_HOME", "XDG_STATE_HOME", "XDG_RUNTIME_DIR"):
            env[key] = str(tmp_path / key)
            Path(env[key]).mkdir(mode=0o700)
        config = Path(env["XDG_CONFIG_HOME"]) / "tuios"
        config.mkdir()
        (config / "config.toml").write_text(
            "[startup]\ndaemon = false\nopen_default_window = true\n"
            "tiled = true\nstart_in_terminal_mode = true\n[shell]\nintegration = 'off'\n")
        # A tiny safe shell wrapper proves a real subprocess starts in this workspace.
        shell = tmp_path / "safe-shell"
        shell.write_text("#!/bin/sh\nprintf '%s' $$ > pane-pid\nprintf 'PANE_READY\\n'\nexec /bin/sh -i\n")
        shell.chmod(0o700)
        env["SHELL"] = str(shell)
        pid, master = pty.fork()
        if pid == 0:
            os.chdir(tmp_path)
            fcntl.ioctl(0, termios.TIOCSWINSZ, struct.pack("HHHH", 36, 120, 0, 0))
            os.execve(binary, [str(binary), "--standalone", "--ascii-only", "--no-animations"], env)
        output = bytearray()
        reaped = False

        def read_until(predicate, description):
            deadline = time.monotonic() + 15
            while time.monotonic() < deadline:
                if predicate():
                    return
                if select.select([master], [], [], 0.1)[0]:
                    try:
                        chunk = os.read(master, 65536)
                    except OSError:
                        break
                    if not chunk:
                        break
                    output.extend(chunk)
            assert predicate(), f"{description}: {output.decode(errors='replace')[-5000:]}"

        try:
            read_until(lambda: b"PANE_READY" in output, "native pane did not render")
            os.write(master, b"printf '%s\\n' \"$((6*7))\" > pane-result; cat pane-result\r")
            result = tmp_path / "pane-result"
            read_until(lambda: result.is_file() and result.read_text() == "42\n" and b"42" in output,
                       "typed shell arithmetic did not execute and render")
            os.write(master, b"exit\r")
            # Leave terminal mode, then quit the now-empty standalone session.
            os.write(master, b"\x02\x1b")
            time.sleep(0.2)
            os.write(master, b"q")
            deadline = time.monotonic() + 10
            status = None
            while time.monotonic() < deadline:
                ended, status = os.waitpid(pid, os.WNOHANG)
                if ended:
                    reaped = True
                    break
                if select.select([master], [], [], 0.1)[0]:
                    try:
                        output.extend(os.read(master, 65536))
                    except OSError:
                        pass
            assert reaped, f"TUI did not quit cleanly: {output.decode(errors='replace')[-3000:]}"
            assert os.waitstatus_to_exitcode(status) == 0
            pane_pid = int((tmp_path / "pane-pid").read_text())
            with pytest.raises(ProcessLookupError):
                os.kill(pane_pid, 0)
            assert not list(Path(env["XDG_RUNTIME_DIR"]).rglob("*.sock")), "standalone mode left a daemon socket"
        finally:
            if not reaped:
                os.kill(pid, signal.SIGTERM)
                os.waitpid(pid, 0)
            os.close(master)
