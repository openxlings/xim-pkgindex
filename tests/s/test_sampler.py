"""Sampler raw payload installation, fail-closed hooks and local dashboard rendering."""
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import time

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
)
from tests.lib.platform_utils import under_test
from tests.lib.xpkg_parser import parse_xpkg

PKG = "sampler"
PKG_FILE = "pkgs/s/sampler.lua"
ROOT = Path(__file__).resolve().parents[2]
VERSION = "1.1.0"
ASSETS = {
    "linux": ("sampler-1.1.0-linux-amd64", "16ebaa71be225d98801cfed6fcfca466002f604a2354a333029ba280c11601b4"),
    "macosx": ("sampler-1.1.0-darwin-amd64", "7b433cff2c4d63a4cc0f4d021278f6ab5e3d1d11efcc2f1e384a09cf2948e931"),
    "windows": ("sampler-1.1.0-windows-amd64.exe", "d3a129deff0e7e1161b293b19130ef174469d1331acb5b0bc0e2513be5b3a51b"),
}


def lua(script, *args):
    command = shutil.which("lua5.4") or shutil.which("lua")
    assert command, "Lua is required to exercise the recipe hooks"
    result = subprocess.run([command, "-", PKG_FILE, *args], input=script, text=True,
                            capture_output=True, cwd=ROOT, timeout=30)
    assert result.returncode == 0, result.stdout + result.stderr
    return result.stdout


def home():
    value = os.environ.get("XLINGS_HOME")
    assert value, "Use a throwaway XLINGS_HOME for native package tests"
    return Path(value)


def xlings(*args):
    suffix = ".exe" if os.name == "nt" else ""
    binary = home() / "bin" / ("xlings" + suffix)
    command = str(binary) if binary.is_file() else shutil.which("xlings")
    assert command, "xlings is required for native package tests"
    result = subprocess.run([command, *args, "--agent"], capture_output=True,
                            text=True, encoding="utf-8", errors="replace", timeout=180)
    output = result.stdout + result.stderr
    assert result.returncode == 0 and "[error]" not in output.lower(), output
    return output


def shim():
    suffix = ".exe" if os.name == "nt" else ""
    subos = os.environ.get("XLINGS_TEST_SUBOS")
    for name in ([subos] if subos else ["current", "default"]):
        directory = home() / "subos" / name / "bin"
        if directory.is_dir():
            return directory / (PKG + suffix)
    pytest.fail("Missing active subos bin directory")


def assert_version():
    result = subprocess.run([str(shim()), "--version"], capture_output=True,
                            text=True, timeout=30)
    assert result.returncode == 0, result.stdout + result.stderr
    assert (result.stdout + result.stderr).strip() == os.environ.get("XLINGS_TEST_VERSION", VERSION)


def assert_dashboard(tmp_path, executable):
    """Use a controlling PTY, sample a local shell builtin, then quit normally."""
    import fcntl
    import pty
    import select
    import signal
    import struct
    import termios

    config = tmp_path / "dashboard.yml"
    config.write_text("textboxes:\n  - title: LOCAL SAMPLE\n    rate-ms: 100\n"
                      "    sample: printf SAMPLER_OFFLINE_OK\n", encoding="utf-8")
    pid, fd = pty.fork()
    if pid == 0:
        os.environ["TERM"] = "xterm-256color"
        os.environ["SHELL"] = "/bin/sh"
        os.chdir(tmp_path)
        os.execv(str(executable), [str(executable), "-c", str(config)])
    data = bytearray()
    rendered = b""
    reaped = False
    try:
        fcntl.ioctl(fd, termios.TIOCSWINSZ, struct.pack("HHHH", 30, 100, 0, 0))
        deadline = time.monotonic() + 15
        while time.monotonic() < deadline:
            if select.select([fd], [], [], 0.1)[0]:
                try:
                    chunk = os.read(fd, 65536)
                except OSError:
                    break
                if not chunk:
                    break
                data.extend(chunk)
                # termbox emits cursor/style escapes between individual characters.
                rendered = re.sub(rb"\x1b\[[0-?]*[ -/]*[@-~]", b"", data)
                if b"SAMPLER_OFFLINE_OK" in rendered:
                    break
        assert b"SAMPLER_OFFLINE_OK" in rendered, bytes(data).decode(errors="replace")
        os.write(fd, b"q")
        deadline = time.monotonic() + 5
        while time.monotonic() < deadline:
            child, status = os.waitpid(pid, os.WNOHANG)
            if child:
                reaped = True
                assert os.waitstatus_to_exitcode(status) == 0, bytes(data)
                break
            if select.select([fd], [], [], 0.1)[0]:
                try:
                    os.read(fd, 65536)
                except OSError:
                    pass
        assert reaped, "Sampler did not exit after q"
    finally:
        if not reaped:
            os.kill(pid, signal.SIGKILL)
            os.waitpid(pid, 0)
        os.close(fd)


class TestStatic:
    @pytest.mark.static
    def test_metadata(self):
        meta = parse_xpkg(PKG_FILE)
        for check in (assert_required_fields, assert_valid_spec, assert_valid_type,
                      assert_valid_xvm_node_kinds, assert_config_registers_package_name):
            check(meta)
        assert_no_typos(PKG_FILE)

    @pytest.mark.static
    def test_official_release_matrix(self):
        rows = lua(r'''
function import() end
dofile(arg[1])
assert(#package.archs == 1 and package.archs[1] == "x86_64")
local expected = {
    linux = "sampler-1.1.0-linux-amd64",
    macosx = "sampler-1.1.0-darwin-amd64",
    windows = "sampler-1.1.0-windows-amd64.exe",
}
for platform, asset in pairs(expected) do
    local section = assert(package.xpm[platform])
    assert(section.latest.ref == "1.1.0")
    local url = section.source:gsub("%${version}", "1.1.0")
    assert(url == "https://github.com/sqshq/sampler/releases/download/v1.1.0/" .. asset)
    local autoupdate = package.extensions.autoupdate.resources.GLOBAL.url[platform].x86_64
    autoupdate = autoupdate:gsub("%${tag}", "v1.1.0"):gsub("%${version}", "1.1.0")
    assert(autoupdate == url)
    local hash = assert(section["1.1.0"].sha256.x86_64)
    assert(#hash == 64 and hash:match("^[0-9a-f]+$"))
    print(table.concat({platform, asset, hash}, "|"))
end
''')
        observed = {line.split("|", 1)[0]: tuple(line.split("|")[1:])
                    for line in rows.splitlines()}
        assert observed == ASSETS

    @pytest.mark.static
    @pytest.mark.parametrize("platform", ["linux", "darwin", "windows"])
    def test_raw_payload_and_failure(self, platform):
        lua(r'''
function import() end
payload = dofile("libs/payload.lua")
dofile(arg[1])
local windows = arg[2] == "windows"
local src = "/cache/windows-parent/sampler-1.1.0-" .. arg[2] .. "-amd64" .. (windows and ".exe" or "")
local dir = "/owned/sampler/1.1.0"
local exe = windows and "sampler.exe" or "sampler"
local files, commands, registrations = {}, {}, {}
pkginfo = {
    install_file = function() return src end,
    install_dir = function() return dir end,
    name = function() return "sampler" end,
}
fs = { mkdir_p = function() end }
os.isfile = function(p) return files[p] ~= nil end
os.mv = function(from, to) files[to], files[from] = files[from], nil end
shell = { exec = function(argv) commands[#commands + 1] = argv end }
xvm = {
    add = function(name, opt) registrations[name] = opt.bindir end,
    remove = function(name) registrations[name] = nil end,
}
assert(not installed())
local ok, err = pcall(install)
assert(not ok and err:find(src, 1, true), "missing download must name its path")
files[src] = "official executable bytes"
assert(install() and installed())
assert(files[dir .. "/" .. exe] == "official executable bytes" and files[src] == nil)
assert(#commands == (windows and 0 or 1), "chmod must not run on Windows")
if not windows then
    assert(commands[1][1] == "chmod" and commands[1][2] == "+x" and commands[1][3] == dir .. "/sampler")
end
assert(config() and registrations.sampler == dir)
assert(uninstall() and registrations.sampler == nil)
files[dir .. "/" .. exe] = nil
assert(not installed())
ok, err = pcall(config)
assert(not ok and err:find(exe, 1, true) and registrations.sampler == nil,
       "missing payload must not produce a broken shim")
files[src] = "official executable bytes"
os.mv = function() end
ok, err = pcall(install)
assert(not ok and err:find(exe, 1, true), "a failed move must not appear successful")
''', platform)


class TestIsolation:
    @pytest.mark.isolation
    def test_subos_compliance(self):
        for check in (assert_no_exec_xvm, assert_no_bashrc_modification,
                      assert_no_direct_path_modification, assert_no_direct_pkg_manager,
                      assert_uses_new_api):
            check(PKG_FILE)
        source = (ROOT / PKG_FILE).read_text(encoding="utf-8")
        assert set(re.findall(r'import\("([^"]+)"\)', source)) <= {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.xvm",
            "xim.pkgindex.payload", "xim.pkgindex.shell",
        }
        assert not re.search(r'\b(?:path\.|is_host\(|os\.(?:host|curdir|arch|exists|execv|files)\(|raise\()', source)


class TestIndex:
    @pytest.mark.index
    def test_register_and_search(self):
        xlings("config", "--add-xpkg", str(ROOT / PKG_FILE))
        assert PKG in xlings("search", under_test(PKG))


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install_reinstall_and_uninstall(self):
        target = under_test(PKG, os.environ.get("XLINGS_TEST_VERSION", VERSION))
        xlings("install", target, "--yes")
        route = shim()
        assert route.is_file()
        exe = "sampler.exe" if os.name == "nt" else "sampler"
        payloads = [p for p in (home() / "data" / "xpkgs").glob("*-x-sampler/*")
                    if (p / exe).is_file()]
        assert payloads, "Install must produce the genuine executable"
        assert_version()
        xlings("install", target, "--yes")
        assert_version()
        xlings("remove", target, "--yes")
        assert not route.exists() and not route.is_symlink()
        assert all(not p.exists() for p in payloads)
        registry = json.loads((route.parent.parent / ".xlings.json").read_text(encoding="utf-8"))
        assert not (registry.get("workspace") or {}).get(PKG)
        xlings("install", target, "--yes")
        assert shim().is_file()
        assert_version()
        xlings("remove", target, "--yes")
        assert not route.exists() and not route.is_symlink()
        assert all(not p.exists() for p in payloads)
        registry = json.loads((route.parent.parent / ".xlings.json").read_text(encoding="utf-8"))
        assert not (registry.get("workspace") or {}).get(PKG)


@pytest.fixture(scope="module")
def installed_sampler():
    target = under_test(PKG, os.environ.get("XLINGS_TEST_VERSION", VERSION))
    xlings("install", target, "--yes")
    route = shim()
    assert route.is_file()
    yield route
    xlings("remove", target, "--yes")
    assert not route.exists() and not route.is_symlink()

class TestVerify:
    @pytest.mark.verify
    def test_version(self, installed_sampler):
        assert_version()

    @pytest.mark.verify
    def test_invalid_configuration_reports_error(self, installed_sampler, tmp_path):
        config = tmp_path / "invalid.yml"
        config.write_text("textboxes: [\n", encoding="utf-8")
        result = subprocess.run([str(installed_sampler), "-c", str(config)], capture_output=True,
                                text=True, timeout=15)
        assert result.returncode != 0
        assert "Failed to read config file" in result.stdout + result.stderr
        assert "yaml:" in result.stdout + result.stderr

    @pytest.mark.verify
    @pytest.mark.skipif(os.name == "nt", reason="POSIX controlling PTY; Windows CLI is covered separately")
    def test_local_dashboard_and_quit(self, installed_sampler, tmp_path):
        assert_dashboard(tmp_path, installed_sampler)
