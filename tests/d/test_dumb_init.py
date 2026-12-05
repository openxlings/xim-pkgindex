"""Tests for Yelp dumb-init's raw static Linux executables."""
import os
from pathlib import Path
import re
import select
import shutil
import signal
import subprocess
import sys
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
    assert_uninstall_succeeds,
    assert_uses_new_api,
    assert_valid_spec,
    assert_valid_type,
    assert_valid_xvm_node_kinds,
    assert_xim_add_succeeds,
    assert_xvm_registered,
)
from tests.lib.platform_utils import skip_if_not, under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "dumb-init"
PKG_FILE = "pkgs/d/dumb-init.lua"
ROOT = Path(__file__).resolve().parents[2]
VERSION = "1.2.5"
HASHES = {
    "x86_64": "e874b55f3279ca41415d290c512a7ba9d08f98041b28ae7c2acb19a545f1c4df",
    "aarch64": "b7d648f97154a99c539b63c55979cd29f005f88430fb383007fe3458340b795e",
}


def _run_lua(script):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter is unavailable")
    return subprocess.run(
        [lua, "-", str(ROOT / PKG_FILE)],
        input=script,
        text=True,
        capture_output=True,
        check=True,
        cwd=ROOT,
        timeout=15,
    ).stdout


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


@pytest.mark.static
class TestStatic:
    def test_metadata(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_valid_xvm_node_kinds(meta)
        assert_config_registers_package_name(meta)
        assert_no_typos(PKG_FILE)
        assert meta.spec == "2"
        assert meta.name == PKG
        assert meta.programs == [PKG]
        assert set(meta.platforms) == {"linux"}
        assert meta.has_install and meta.has_installed
        assert meta.has_config and meta.has_uninstall

    def test_official_resource_matrix(self):
        output = _run_lua(r'''
import = function() end
dofile(arg[1])
local linux = assert(package.xpm.linux)
assert(package.xpm.source == nil)
assert(#package.archs == 2 and package.archs[1] == "x86_64" and package.archs[2] == "aarch64")
assert(linux.latest.ref == "1.2.5")
local release = assert(linux["1.2.5"])
local update = assert(package.extensions.autoupdate)
assert(update.source == "https://github.com/Yelp/dumb-init/releases")
assert(update.resources.GLOBAL.required == true)
for _, arch in ipairs(package.archs) do
    local digest = assert(release.sha256[arch])
    assert(#digest == 64 and digest:match("^[0-9a-f]+$"))
    local install_url = linux.source:gsub("%${version}", "1.2.5"):gsub("%${arch}", arch)
    local update_url = update.resources.GLOBAL.url.linux[arch]
        :gsub("%${tag}", "v1.2.5"):gsub("%${version}", "1.2.5")
    assert(install_url == update_url)
    print(arch .. "\t" .. digest .. "\t" .. install_url)
end
for arch in pairs(release.sha256) do assert(arch == "x86_64" or arch == "aarch64") end
''')
        actual = {}
        for line in output.splitlines():
            arch, digest, url = line.split("\t")
            actual[arch] = (digest, url)
        assert actual == {
            "x86_64": (
                HASHES["x86_64"],
                "https://github.com/Yelp/dumb-init/releases/download/v1.2.5/dumb-init_1.2.5_x86_64",
            ),
            "aarch64": (
                HASHES["aarch64"],
                "https://github.com/Yelp/dumb-init/releases/download/v1.2.5/dumb-init_1.2.5_aarch64",
            ),
        }

    def test_hooks_check_and_install_the_raw_executable(self):
        _run_lua(r'''
import = function() end
dofile(arg[1])
local files, commands, additions, removals = {}, {}, {}, {}
pkginfo = {
    install_file = function() return "/cache/dumb-init_1.2.5_x86_64" end,
    install_dir = function() return "/installed/dumb-init/1.2.5" end,
}
os.isfile = function(path) return files[path] == true end
os.tryrm = function() end
os.mv = function(src, dst)
    assert(src == "/cache/dumb-init_1.2.5_x86_64")
    assert(dst == "/installed/dumb-init/1.2.5/dumb-init")
    files[src] = nil
    files[dst] = true
end
fs = { mkdir_p = function(path) assert(path == "/installed/dumb-init/1.2.5") end }
system = { exec = function(command) commands[#commands + 1] = command end }
payload = {
    present = function(list)
        for _, name in ipairs(list) do
            if not files["/installed/dumb-init/1.2.5/" .. name] then return false end
        end
        return true
    end,
    require = function(list)
        assert(#list == 1 and list[1] == "dumb-init")
        assert(files["/installed/dumb-init/1.2.5/dumb-init"])
        return true
    end,
}
xvm = {
    add = function(name, options) additions[#additions + 1] = {name, options} end,
    remove = function(name) removals[#removals + 1] = name end,
}
assert(not installed())
files["/cache/dumb-init_1.2.5_x86_64"] = true
assert(install())
assert(installed())
assert(#commands == 1 and commands[1] == 'chmod +x "/installed/dumb-init/1.2.5/dumb-init"')
assert(config())
assert(#additions == 1 and additions[1][1] == "dumb-init")
assert(additions[1][2].bindir == "/installed/dumb-init/1.2.5")
assert(uninstall())
assert(#removals == 1 and removals[1] == "dumb-init")
files["/installed/dumb-init/1.2.5/dumb-init"] = nil
assert(not installed())
files["/cache/dumb-init_1.2.5_x86_64"] = nil
local ok, err = pcall(install)
assert(ok == false and tostring(err):find("downloaded executable is missing", 1, true))
''')


@pytest.mark.isolation
class TestIsolation:
    @pytest.mark.parametrize("check", [
        assert_no_exec_xvm,
        assert_no_bashrc_modification,
        assert_no_direct_path_modification,
        assert_no_direct_pkg_manager,
        assert_uses_new_api,
    ])
    def test_subos_policy(self, check):
        check(PKG_FILE)

    def test_portable_api_boundary(self, meta):
        assert set(meta.imports) == {
            "xim.libxpkg.fs",
            "xim.libxpkg.pkginfo",
            "xim.libxpkg.system",
            "xim.libxpkg.xvm",
            "xim.pkgindex.payload",
        }
        assert not re.search(r"\b(?:path\.|is_host\(|os\.host\(|raise\(|try\s*\{)", meta.raw_content)


@pytest.mark.index
def test_index_registration():
    assert_xim_add_succeeds(PKG_FILE)


@pytest.fixture(scope="module")
def installed():
    assert_install_succeeds(under_test(PKG, VERSION), timeout=180)
    try:
        candidates = [
            path for path in Path(xlings_home()).glob("subos/*/bin/dumb-init")
            if path.is_file()
        ]
        assert candidates, "xlings did not create a dumb-init shim"
        yield candidates[0]
    finally:
        assert_uninstall_succeeds(under_test(PKG, VERSION))
        assert not list(Path(xlings_home()).glob("subos/*/bin/dumb-init")), "uninstall left a shim"
        assert not list(Path(xlings_home()).glob(f"data/xpkgs/*-x-{PKG}/{VERSION}/dumb-init")), "uninstall left the payload"


@pytest.mark.lifecycle
@skip_if_not("linux")
def test_install_and_xvm_registration(installed):
    assert installed.is_file()
    assert_xvm_registered(PKG)
    result = subprocess.run(
        [str(installed), "--version"],
        capture_output=True,
        text=True,
        timeout=15,
    )
    assert result.returncode == 0, result.stderr
    assert VERSION in result.stdout + result.stderr


@pytest.mark.verify
@skip_if_not("linux")
def test_native_binary_is_static(installed):
    candidates = list(Path(xlings_home()).glob(f"data/xpkgs/*-x-{PKG}/{VERSION}/dumb-init"))
    assert candidates, "installed native dumb-init executable is missing"
    native = candidates[0]
    assert os.access(native, os.X_OK)
    file_result = subprocess.run(["file", str(native)], capture_output=True, text=True, timeout=10)
    assert file_result.returncode == 0
    assert "statically linked" in file_result.stdout
    program_headers = subprocess.run(
        ["readelf", "-l", str(native)], capture_output=True, text=True, timeout=10
    )
    assert program_headers.returncode == 0
    assert "INTERP" not in program_headers.stdout


@pytest.mark.verify
@skip_if_not("linux")
def test_transparent_stdout_and_exit_code(installed):
    result = subprocess.run(
        [str(installed), "--", "sh", "-c", "printf 'dumb-init-passthrough\\n'; exit 23"],
        capture_output=True,
        text=True,
        timeout=15,
    )
    assert result.returncode == 23
    assert result.stdout == "dumb-init-passthrough\n"


@pytest.mark.verify
@skip_if_not("linux")
def test_forwards_sigterm_and_reaps_child(installed):
    child_code = (
        "import os, signal, sys, time; "
        "signal.signal(signal.SIGTERM, lambda *_: sys.exit(42)); "
        "print(os.getpid(), flush=True); time.sleep(30)"
    )
    process = subprocess.Popen(
        [str(installed), "--", shutil.which("python3") or sys.executable, "-c", child_code],
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        text=True,
        start_new_session=True,
    )
    child_pid = None
    try:
        ready, _, _ = select.select([process.stdout], [], [], 5)
        assert ready, "dumb-init child did not start"
        child_pid = int(process.stdout.readline().strip())
        os.kill(process.pid, signal.SIGTERM)
        assert process.wait(timeout=10) == 42
        deadline = time.monotonic() + 3
        while time.monotonic() < deadline:
            try:
                os.kill(child_pid, 0)
            except ProcessLookupError:
                break
            time.sleep(0.05)
        else:
            pytest.fail("dumb-init left its child process running")
    finally:
        if child_pid is not None:
            try:
                os.kill(child_pid, signal.SIGKILL)
            except ProcessLookupError:
                pass
        if process.poll() is None:
            process.kill()
            process.wait(timeout=5)
        process.stdout.close()
        process.stderr.close()
