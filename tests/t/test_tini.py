"""Tini raw-static installation and non-PID1 process supervision."""
import os
from pathlib import Path
import re
import selectors
import shutil
import signal
import subprocess
import sys

import pytest

from tests.lib.assertions import (
    assert_config_registers_package_name,
    assert_install_succeeds,
    assert_no_bashrc_modification,
    assert_no_direct_path_modification,
    assert_no_direct_pkg_manager,
    assert_no_exec_xvm,
    assert_required_fields,
    assert_uses_new_api,
    assert_valid_spec,
    assert_valid_type,
    assert_valid_xvm_node_kinds,
    assert_xim_add_succeeds,
)
from tests.lib.platform_utils import skip_if_not, under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG_FILE = "pkgs/t/tini.lua"
ROOT = Path(__file__).resolve().parents[2]
VERSION = "0.19.0"


def run_lua(script, *args):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter unavailable")
    return subprocess.run(
        [lua, "-", *map(str, args)], input=script, cwd=ROOT,
        capture_output=True, text=True, check=True, timeout=15,
    ).stdout


def tini_shim():
    base = Path(xlings_home()) / "subos"
    for name in (os.environ.get("XLINGS_TEST_SUBOS", "current"), "default"):
        shim = base / name / "bin/tini"
        if shim.is_file():
            return str(shim)
    pytest.fail(f"Missing installed Tini shim under {base}")


@pytest.mark.static
def test_metadata():
    meta = parse_xpkg(PKG_FILE)
    assert_required_fields(meta)
    assert_valid_spec(meta)
    assert_valid_type(meta)
    assert_config_registers_package_name(meta)
    assert_valid_xvm_node_kinds(meta)
    assert meta.spec == "2"
    assert meta.programs == ["tini"]
    assert set(meta.platforms) == {"linux"}


@pytest.mark.static
def test_resource_resolution():
    run_lua('''
import = function() end
dofile(arg[1])
local entry = package.xpm.linux[arg[2]]
assert(package.xpm.linux.latest.ref == arg[2])
assert(#package.archs == 2)
for _, arch in ipairs(package.archs) do
    local alias = ({x86_64 = "amd64", aarch64 = "arm64"})[arch]
    assert(entry.arch_alias[arch] == alias)
    assert(#entry.sha256[arch] == 64 and entry.sha256[arch]:match("^%x+$"))
    local url = package.xpm.source:gsub("%${version}", arg[2])
        :gsub("%${arch_alias}", alias)
    assert(url == "https://github.com/krallin/tini/releases/download/v" .. arg[2] .. "/tini-static-" .. alias)
    local update = package.extensions.autoupdate.resources.GLOBAL.url.linux[arch]
        :gsub("%${tag}", "v" .. arg[2])
    assert(url == update)
end
''', PKG_FILE, VERSION)


@pytest.mark.static
@skip_if_not("linux")
@pytest.mark.parametrize("filename", ["tini-static-amd64", "tini-static-arm64"])
def test_raw_filename_and_permissions(tmp_path, filename):
    source = tmp_path / filename
    source.write_text("#!/bin/sh\nexit 37\n", encoding="utf-8")
    source.chmod(0o644)
    destination = tmp_path / "installed 'payload $literal"
    run_lua('''
import = function() end
os.host = function() return "linux" end
local function execute(cmd)
    local ok = os.execute(cmd)
    assert(ok == true or ok == 0, cmd)
end
system = {exec = execute}
shell = assert(loadfile("libs/shell.lua"))()
os.isfile = function(path)
    local f = io.open(path, "rb")
    if f then f:close(); return true end
    return false
end
os.cp = function(src, dst) execute("cp " .. shell.quote(src) .. " " .. shell.quote(dst)) end
fs = {mkdir_p = function(path) execute("mkdir -p " .. shell.quote(path)) end}
pkginfo = {
    install_file = function() return arg[2] end,
    install_dir = function() return arg[3] end,
    name = function() return "tini" end,
}
payload = assert(loadfile("libs/payload.lua"))()
dofile(arg[1])
assert(not installed())
assert(install())
assert(installed())
execute(shell.quote(arg[3] .. "/tini") .. " || test $? = 37")
os.remove(arg[3] .. "/tini")
assert(not installed(), "an empty install directory is not an installed Tini")
os.remove(arg[2])
local ok, err = pcall(install)
assert(not ok and tostring(err):find("missing downloaded binary", 1, true))
''', PKG_FILE, source, destination)


@pytest.mark.isolation
def test_isolation():
    meta = parse_xpkg(PKG_FILE)
    assert_no_exec_xvm(PKG_FILE)
    assert_no_bashrc_modification(PKG_FILE)
    assert_no_direct_path_modification(PKG_FILE)
    assert_no_direct_pkg_manager(PKG_FILE)
    assert_uses_new_api(PKG_FILE)
    assert set(meta.imports) <= {
        "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.xvm",
        "xim.pkgindex.payload", "xim.pkgindex.shell",
    }
    assert not re.search(r"\b(?:path\.|os\.(?:host|arch|curdir|exists|execv|files)\(|raise\(|try\s*\{)", meta.raw_content)


@pytest.mark.index
def test_register():
    assert_xim_add_succeeds(PKG_FILE)


@pytest.mark.lifecycle
@skip_if_not("linux")
def test_install():
    assert_install_succeeds(under_test("tini", VERSION))
    assert Path(tini_shim()).is_file()


@pytest.mark.verify
@skip_if_not("linux")
def test_version_and_child_exit_status():
    version = subprocess.run([tini_shim(), "--version"], text=True, capture_output=True, timeout=10)
    assert version.returncode == 0, version.stderr
    assert VERSION in version.stdout
    child = subprocess.run(
        [tini_shim(), "-s", "--", sys.executable, "-I", "-c",
         "import sys; print('tini-child-stdout'); print('tini-child-stderr', file=sys.stderr); sys.exit(37)"],
        text=True, capture_output=True, timeout=10,
    )
    assert child.returncode == 37, child.stdout + child.stderr
    assert child.stdout == "tini-child-stdout\n"
    assert child.stderr == "tini-child-stderr\n"


@pytest.mark.verify
@skip_if_not("linux")
def test_signal_forwarding():
    code = """
import signal, sys
signal.signal(signal.SIGTERM, lambda *_: sys.exit(42))
signal.alarm(15)
print('ready', flush=True)
signal.pause()
"""
    process = subprocess.Popen(
        [tini_shim(), "-s", "--", sys.executable, "-I", "-c", code],
        stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True,
    )
    try:
        with selectors.DefaultSelector() as selector:
            selector.register(process.stdout, selectors.EVENT_READ)
            assert selector.select(timeout=10), "child did not become ready"
            assert process.stdout.readline() == "ready\n"
        process.send_signal(signal.SIGTERM)
        stdout, stderr = process.communicate(timeout=10)
        assert process.returncode == 42, stdout + stderr
    finally:
        # The child's alarm also bounds its life if forwarding is broken.
        if process.poll() is None:
            process.terminate()
            try:
                process.communicate(timeout=20)
            except subprocess.TimeoutExpired:
                process.kill()
                process.communicate(timeout=5)


@pytest.mark.verify
@skip_if_not("linux")
def test_subreaper_adopts_and_reaps_orphan():
    code = """
import os, pathlib, signal, time
release_r, release_w = os.pipe()
pid_r, pid_w = os.pipe()
intermediate = os.fork()
if intermediate == 0:
    leaf = os.fork()
    if leaf == 0:
        os.close(release_w)
        os.read(release_r, 1)
        os._exit(0)
    os.write(pid_w, str(leaf).encode())
    os._exit(0)
os.close(pid_w)
leaf = int(os.read(pid_r, 32))
os.waitpid(intermediate, 0)
status = pathlib.Path('/proc') / str(leaf) / 'status'
try:
    # The orphan must belong to Tini, not this direct child or the host PID 1.
    parent = next(line for line in status.read_text().splitlines() if line.startswith('PPid:'))
    assert int(parent.split()[1]) == os.getppid(), parent
    os.write(release_w, b'x')
    deadline = time.monotonic() + 5
    while status.exists() and time.monotonic() < deadline:
        time.sleep(0.01)
    assert not status.exists(), 'orphan remained a zombie under Tini'
    print('orphan-adopted-and-reaped')
finally:
    os.close(release_w)
    if status.exists():
        try:
            os.kill(leaf, signal.SIGKILL)
        except ProcessLookupError:
            pass
"""
    result = subprocess.run(
        [tini_shim(), "-s", "--", sys.executable, "-I", "-c", code],
        text=True, capture_output=True, timeout=15,
    )
    assert result.returncode == 0, result.stdout + result.stderr
    assert result.stdout == "orphan-adopted-and-reaped\n"
