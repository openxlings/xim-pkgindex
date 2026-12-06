"""Amfora metadata, isolation, native install, and offline gemtext rendering."""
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

PKG = "amfora"
PKG_FILE = "pkgs/a/amfora.lua"
VERSION = "1.11.0"
REPO = Path(__file__).resolve().parents[2]


def _xlings(*args):
    suffix = ".exe" if os.name == "nt" else ""
    binary = Path(xlings_home()) / "bin" / ("xlings" + suffix)
    command = str(binary) if binary.is_file() else shutil.which("xlings")
    assert command, "xlings is required"
    result = subprocess.run(
        [command, *args], capture_output=True, text=True, encoding="utf-8",
        errors="replace", timeout=180,
    )
    out = result.stdout + result.stderr
    assert result.returncode == 0 and "[error]" not in out.lower(), out
    return out


def _shim():
    base = Path(xlings_home()) / "subos"
    subos = os.environ.get("XLINGS_TEST_SUBOS", "current")
    bindir = base / subos / "bin"
    if subos == "current" and not bindir.is_dir():
        bindir = base / "default" / "bin"
    binary = bindir / ("amfora.exe" if os.name == "nt" else "amfora")
    assert binary.is_file(), f"Missing installed shim: {binary}"
    return binary


def _browser_env(root):
    # Amfora creates config, bookmarks and logs even during some CLI probes.
    env = os.environ.copy()
    for key, leaf in {
        "HOME": "home", "USERPROFILE": "home", "APPDATA": "appdata",
        "XDG_CONFIG_HOME": "config", "XDG_CACHE_HOME": "cache",
        "XDG_DATA_HOME": "data",
    }.items():
        directory = root / leaf
        directory.mkdir(exist_ok=True)
        env[key] = str(directory)
    env["TERM"] = "xterm-256color"
    return env


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_metadata(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert meta.spec == "2"
        assert_valid_type(meta)
        assert_no_typos(PKG_FILE)
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)

    @pytest.mark.static
    def test_complete_upstream_matrix(self):
        lua = shutil.which("lua5.4") or shutil.which("lua")
        assert lua, "Lua is required to evaluate the resource matrix"
        subprocess.run([lua, "-", PKG_FILE], cwd=REPO, check=True, text=True, input=r'''
import = function() end
dofile(arg[1])
local templates = package.extensions.autoupdate.resources.GLOBAL.url
local expected = {linux = {x86_64 = true, aarch64 = true},
                  macosx = {x86_64 = true}, windows = {x86_64 = true}}
local total = 0
for platform, arches in pairs(expected) do
    local p = assert(package.xpm[platform])
    local version = p.latest.ref
    for arch, resource in pairs(p[version]) do
        assert(arches[arch], "unsupported architecture advertised")
        assert(#resource.sha256 == 64 and resource.sha256:match("^%x+$"))
        local url = templates[platform][arch]:gsub("%${tag}", "v" .. version)
        url = url:gsub("%${version}", version)
        assert(url == resource.url)
        arches[arch] = nil
        total = total + 1
    end
    assert(next(arches) == nil, "missing upstream architecture")
end
assert(total == 4)
''')


class TestIsolation:
    @pytest.mark.isolation
    def test_isolation_contract(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        src = (REPO / PKG_FILE).read_text(encoding="utf-8")
        assert set(re.findall(r'import\("([^"]+)"\)', src)) <= {
            "xim.libxpkg.pkginfo", "xim.libxpkg.xvm", "xim.libxpkg.fs",
            "xim.pkgindex.payload", "xim.pkgindex.shell",
        }
        assert not re.search(r'\b(?:path\.|is_host\(|os\.host\(|raise\()', src)


class TestIndex:
    @pytest.mark.index
    def test_register(self):
        _xlings("config", "--add-xpkg", str(REPO / PKG_FILE), "--agent")


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        _xlings("install", under_test(PKG), "--yes", "--agent")
        assert _shim().is_file()


class TestVerify:
    @pytest.mark.verify
    def test_version_and_usage(self, tmp_path):
        env = _browser_env(tmp_path)
        for flag, expected in (
            ("--version", os.environ.get("XLINGS_TEST_VERSION", VERSION)),
            ("--help", "amfora [URL]"),
        ):
            result = subprocess.run([str(_shim()), flag], env=env, text=True,
                                    capture_output=True, timeout=15)
            assert result.returncode == 0, result.stdout + result.stderr
            assert expected in result.stdout

    @pytest.mark.verify
    def test_registered(self, monkeypatch):
        monkeypatch.setenv("XLINGS_TEST_SUBOS", os.environ.get("XLINGS_TEST_SUBOS", "default"))
        assert_xvm_registered(PKG)

    @pytest.mark.verify
    @pytest.mark.skipif(os.name == "nt", reason="stdlib PTY is POSIX-only; Windows probes CLI and xvm")
    def test_offline_gemtext_in_real_terminal(self, tmp_path):
        import fcntl
        import pty
        import select
        import signal
        import struct
        import termios

        page = tmp_path / "fixture.gmi"
        page.write_text("# OfflineGemtextTitle\n\nControlledBrowserPayload\n", encoding="utf-8")
        env = _browser_env(tmp_path)
        command = str(_shim())
        pid, terminal = pty.fork()
        if pid == 0:
            os.execve(command, [command, str(page)], env)
        output = bytearray()
        exited = False
        try:
            fcntl.ioctl(terminal, termios.TIOCSWINSZ, struct.pack("HHHH", 30, 120, 0, 0))
            deadline = time.monotonic() + 15
            while time.monotonic() < deadline:
                if select.select([terminal], [], [], 0.1)[0]:
                    try:
                        chunk = os.read(terminal, 65536)
                    except OSError:
                        break
                    if not chunk:
                        break
                    output.extend(chunk)
                    text = re.sub(rb"\x1b\[[0-?]*[ -/]*[@-~]", b"", output)
                    if b"OfflineGemtextTitle" in text and b"ControlledBrowserPayload" in text:
                        break
            else:
                pytest.fail(f"Gemtext was not rendered: {output[-4000:]!r}")
            text = re.sub(rb"\x1b\[[0-?]*[ -/]*[@-~]", b"", output)
            assert b"OfflineGemtextTitle" in text and b"ControlledBrowserPayload" in text, output
            os.write(terminal, b"Q")
            deadline = time.monotonic() + 5
            while time.monotonic() < deadline:
                done, status = os.waitpid(pid, os.WNOHANG)
                if done:
                    exited = True
                    assert os.waitstatus_to_exitcode(status) == 0, output
                    break
                if select.select([terminal], [], [], 0.1)[0]:
                    try:
                        os.read(terminal, 65536)
                    except OSError:
                        pass
            assert exited, "Browser did not exit after its quit key"
        finally:
            if not exited:
                os.kill(pid, signal.SIGKILL)
                os.waitpid(pid, 0)
            os.close(terminal)
