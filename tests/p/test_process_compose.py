"""Official process-compose resources and an offline, bounded orchestration workflow."""
import json
import os
from pathlib import Path
import re
import shlex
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
    assert_no_exec_xvm,
    assert_no_direct_pkg_manager,
    assert_no_typos,
    assert_required_fields,
    assert_uses_new_api,
    assert_valid_spec,
    assert_valid_type,
    assert_xim_add_succeeds,
)
from tests.lib.platform_utils import current_platform, under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "process-compose"
PKG_FILE = "pkgs/p/process-compose.lua"
VERSION = "1.124.0"
ROOT = Path(__file__).resolve().parents[2]
NATIVE = pytest.mark.skipif(current_platform() not in {"linux", "macosx", "windows"},
                            reason="upstream does not provide this operating system")


def _lua(script):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter unavailable")
    result = subprocess.run([lua, "-", PKG_FILE], input=script, text=True,
                            capture_output=True, cwd=ROOT, timeout=10)
    assert result.returncode == 0, result.stdout + result.stderr


@pytest.mark.static
def test_metadata_and_complete_resource_matrix():
    meta = parse_xpkg(PKG_FILE)
    assert_required_fields(meta)
    assert_valid_spec(meta)
    assert_valid_type(meta)
    assert_config_registers_package_name(meta)
    assert_no_typos(PKG_FILE)
    _lua(r'''
import = function() end
dofile(arg[1])
assert(package.spec == "2" and package.xvm_enable)
assert(#package.programs == 1 and package.programs[1] == "process-compose")
assert(#package.archs == 2 and package.archs[1] == "x86_64" and package.archs[2] == "aarch64")
local updater = package.extensions.autoupdate
assert(updater.source == "https://github.com/F1bonacc1/process-compose/releases")
assert(not updater.resources.CN)
local count = 0
for platform, osname in pairs({linux = "linux", macosx = "darwin", windows = "windows"}) do
    local p = assert(package.xpm[platform])
    local version = assert(p.latest.ref)
    local entry = assert(p[version])
    assert(not p.deps, "official CGO-disabled executables need no package runtime")
    for arch, alias in pairs({x86_64 = "amd64", aarch64 = "arm64"}) do
        assert(entry.arch_alias[arch] == alias)
        local hash = assert(entry.sha256[arch])
        assert(#hash == 64 and hash:match("^%x+$"))
        local ext = platform == "windows" and ".zip" or ".tar.gz"
        local expected = "https://github.com/F1bonacc1/process-compose/releases/download/v"
            .. version .. "/process-compose_" .. osname .. "_" .. alias .. ext
        local resource = p.source:gsub("%${version}", version):gsub("%${arch_alias}", alias)
        local automatic = updater.resources.GLOBAL.url[platform][arch]:gsub("%${tag}", "v" .. version)
        assert(resource == expected and automatic == expected)
        count = count + 1
    end
end
assert(count == 6)
''')


@pytest.mark.static
@pytest.mark.parametrize("windows", [False, True])
def test_missing_payload_is_rejected_and_hooks_do_not_start_processes(windows):
    _lua(r'''
import = function() end
payload = dofile("libs/payload.lua")
dofile(arg[1])
local windows = WINDOWS
local exe = windows and "process-compose.exe" or "process-compose"
local files = {}
pkginfo = {
    install_file = function() return "/cache/process-compose_" .. (windows and "windows_amd64.zip" or "linux_amd64.tar.gz") end,
    install_dir = function() return "/installed/process-compose" end,
    name = function() return "process-compose" end,
}
os.isfile = function(p) return files[p] == true end
os.host = function() return windows and "windows" or "linux" end
os.tryrm = function() end
fs = {mkdir_p = function() end}
log = {info = function() end}
os.mv = function(src, dst) assert(files[src]); files[src] = nil; files[dst] = true end
local chmod = false
shell = {exec = function(argv)
    assert(not windows and #argv == 3 and argv[1] == "chmod" and argv[2] == "+x")
    assert(argv[3] == "/installed/process-compose/process-compose")
    chmod = true
end}
winpath = {native = function(p) return p end}
system = {exec = function(command)
    assert(windows and command:find("System32\\tar.exe", 1, true))
    for _, file in ipairs({exe, "LICENSE", "README.md"}) do
        files["/installed/process-compose/" .. file] = true
    end
end}
local registered = false
xvm = {
    add = function(name, opts)
        assert(name == "process-compose" and opts.bindir == "/installed/process-compose")
        registered = true
    end,
    remove = function(name) assert(name == "process-compose"); registered = false end,
}
assert(not installed())
for _, file in ipairs({exe, "LICENSE", "README.md"}) do files["/cache/" .. file] = true end
assert(install() and installed())
assert(chmod == not windows)
assert(config() and registered)
assert(uninstall() and not registered)
for _, file in ipairs({exe, "LICENSE", "README.md"}) do
    files["/installed/process-compose/" .. file] = nil
    assert(not installed(), "missing payload accepted: " .. file)
    local ok, err = pcall(function() payload.require({exe, "LICENSE", "README.md"}) end)
    assert(not ok and tostring(err):find(file, 1, true))
    files["/installed/process-compose/" .. file] = true
end
if not windows then
    local ok, err = pcall(install)
    assert(not ok and tostring(err):find("missing extracted file", 1, true))
end
'''.replace("WINDOWS", "true" if windows else "false"))


@pytest.mark.isolation
def test_isolation():
    for check in (assert_no_exec_xvm, assert_no_bashrc_modification,
                  assert_no_direct_path_modification, assert_no_direct_pkg_manager,
                  assert_uses_new_api):
        check(PKG_FILE)
    src = (ROOT / PKG_FILE).read_text()
    assert set(re.findall(r'import\("([^"]+)"\)', src)) == {
        "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.xvm",
        "xim.pkgindex.payload", "xim.pkgindex.shell",
    }
    assert not re.search(r"\b(?:path\.|os\.(?:host|arch|curdir|exists)\(|is_host\(|raise\()", src)


@pytest.mark.index
def test_register_in_isolated_home(tmp_path, monkeypatch):
    monkeypatch.setenv("HOME", str(tmp_path))
    monkeypatch.setenv("USERPROFILE", str(tmp_path))
    monkeypatch.setenv("XLINGS_HOME", str(tmp_path / "xlings"))
    monkeypatch.setenv("XDG_CONFIG_HOME", str(tmp_path / "config"))
    for index in ("xim-pkgindex", "xim-pkgindex-local"):
        shutil.copytree(ROOT / "libs", tmp_path / "xlings/data" / index / "libs")
    assert_xim_add_succeeds(PKG_FILE)
    assert (tmp_path / "xlings/data/xim-pkgindex-local" / PKG_FILE).is_file()


@NATIVE
@pytest.mark.lifecycle
def test_install():
    assert_install_succeeds(under_test(PKG, os.environ.get("XLINGS_TEST_VERSION", VERSION)), timeout=240)


@pytest.fixture
def executable():
    home = Path(xlings_home())
    name = PKG + (".exe" if os.name == "nt" else "")
    shim = next((home / "subos" / subos / "bin" / name for subos in ("current", "default")
                 if (home / "subos" / subos / "bin" / name).is_file()), None)
    assert shim is not None, "process-compose shim is missing"
    namespace = under_test(PKG).split(":", 1)[0]
    payload = home / "data/xpkgs" / f"{namespace}-x-{PKG}" / os.environ.get("XLINGS_TEST_VERSION", VERSION)
    for file in (name, "LICENSE", "README.md"):
        assert (payload / file).is_file(), f"missing payload: {file}"
    return shim


@NATIVE
@pytest.mark.verify
def test_non_tui_dependency_workflow(executable, tmp_path):
    env = {k: v for k, v in os.environ.items() if not k.startswith("PC_")}
    env.update(HOME=str(tmp_path), USERPROFILE=str(tmp_path),
               XDG_CONFIG_HOME=str(tmp_path / "config"), PROC_COMP_CONFIG=str(tmp_path),
               PC_LOG_FILE=str(tmp_path / "process-compose.log"))
    version = subprocess.run([str(executable), "version"], env=env, cwd=tmp_path,
                             text=True, capture_output=True, timeout=10)
    assert version.returncode == 0, version.stdout + version.stderr
    assert os.environ.get("XLINGS_TEST_VERSION", VERSION) in version.stdout + version.stderr
    # Both child processes do finite local file I/O and terminate themselves.
    # No HTTP listener, detached mode, health probe, watcher or external service.
    (tmp_path / "producer.py").write_text(
        "from pathlib import Path\nPath('produced.txt').write_text('orchestration-ok')\n"
        "print('producer-ok', flush=True)\n")
    (tmp_path / "consumer.py").write_text(
        "from pathlib import Path\nvalue = Path('produced.txt').read_text()\n"
        "assert value == 'orchestration-ok'\nPath('consumed.txt').write_text(value)\n"
        "print('consumer-ok', flush=True)\n")
    def command(script):
        # Avoid backslash escapes in process-compose's YAML preprocessing on Windows.
        argv = [Path(sys.executable).as_posix(), (tmp_path / script).as_posix()]
        return subprocess.list2cmdline(argv) if os.name == "nt" else shlex.join(argv)
    config = {
        "version": "0.5",
        "shell": {"shell_command": "cmd.exe" if os.name == "nt" else "/bin/sh",
                  "shell_argument": "/c" if os.name == "nt" else "-c"},
        "processes": {
            "producer": {"command": command("producer.py")},
            "consumer": {"command": command("consumer.py"),
                         "depends_on": {"producer": {"condition": "process_completed_successfully"}}},
        },
    }
    config_path = tmp_path / "process-compose.yaml"
    config_path.write_text(json.dumps(config))  # JSON is a YAML subset.
    args = [str(executable), "--no-server", "--disable-dotenv", "--no-watch", "-t=false",
            "-f", str(config_path), "up"]
    child = subprocess.Popen(args, cwd=tmp_path, env=env, stdout=subprocess.PIPE,
                             stderr=subprocess.PIPE, text=True, start_new_session=os.name != "nt")
    try:
        stdout, stderr = child.communicate(timeout=25)
    finally:
        if child.poll() is None:
            if os.name == "nt":
                child.kill()
            else:
                os.killpg(child.pid, signal.SIGKILL)
            child.communicate(timeout=5)
    assert child.returncode == 0, stdout + stderr
    assert (tmp_path / "produced.txt").read_text() == "orchestration-ok"
    assert (tmp_path / "consumed.txt").read_text() == "orchestration-ok"
    assert "producer-ok" in stdout + stderr
    assert "consumer-ok" in stdout + stderr
