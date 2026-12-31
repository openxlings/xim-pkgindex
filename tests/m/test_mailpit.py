"""Mailpit's resource, isolated lifecycle and loopback-only SMTP/API contracts."""
import contextlib
from email.message import EmailMessage
import json
import os
from pathlib import Path
import re
import shutil
import smtplib
import socket
import subprocess
import time
from urllib.error import URLError
from urllib.request import ProxyHandler, build_opener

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
)
from tests.lib.platform_utils import under_test
from tests.lib.xlings_client import place_client
from tests.lib.xpkg_parser import parse_xpkg

ROOT = Path(__file__).resolve().parents[2]
RECIPE = ROOT / "pkgs/m/mailpit.lua"
VERSION = "1.34.1"


def run_lua(script):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter is unavailable")
    subprocess.run([lua, "-", str(RECIPE)], input=script, text=True,
                   capture_output=True, check=True, cwd=ROOT)


@pytest.mark.static
def test_metadata():
    meta = parse_xpkg(str(RECIPE))
    assert_required_fields(meta)
    assert_valid_spec(meta)
    assert_valid_type(meta)
    assert_no_typos(str(RECIPE))
    assert_config_registers_package_name(meta)


@pytest.mark.static
def test_resource_matrix_and_updater_agree():
    run_lua('''
import = function() end
dofile(arg[1])
assert(package.spec == "2" and package.xvm_enable)
assert(#package.archs == 2 and package.archs[1] == "x86_64" and package.archs[2] == "aarch64")
assert(#package.programs == 1 and package.programs[1] == "mailpit")
local auto = package.extensions.autoupdate
assert(auto.source == "https://github.com/axllent/mailpit/releases")
assert(auto.resources.CN == nil)
local count = 0
for platform, upstream in pairs({linux = "linux", macosx = "darwin", windows = "windows"}) do
    local p = assert(package.xpm[platform])
    local version = p.latest.ref
    assert(version == "1.34.1")
    local entry = assert(p[version])
    for arch, alias in pairs({x86_64 = "amd64", aarch64 = "arm64"}) do
        local ext = platform == "windows" and ".zip" or ".tar.gz"
        local expected = "https://github.com/axllent/mailpit/releases/download/v" .. version .. "/mailpit-" .. upstream .. "-" .. alias .. ext
        local url, digest
        if entry.arch_alias then
            -- the template form: one source, an alias and a digest per architecture
            assert(entry.arch_alias[arch] == alias)
            digest = assert(entry.sha256[arch])
            url = p.source:gsub("%${version}", version):gsub("%${arch_alias}", alias)
        else
            -- the explicit form the updater writes: a url and a digest per architecture
            url, digest = assert(entry[arch].url), assert(entry[arch].sha256)
        end
        assert(#digest == 64 and digest:match("^%x+$"))
        assert(url == expected)
        assert(auto.resources.GLOBAL.url[platform][arch]:gsub("%${tag}", "v" .. version) == url)
        count = count + 1
    end
end
assert(count == 6)
''')


@pytest.mark.static
@pytest.mark.parametrize("windows", [False, True])
def test_hooks_assert_payload_and_only_register_command(windows):
    run_lua('''
import = function() end
winpath = dofile("libs/winpath.lua")
payload = dofile("libs/payload.lua")
dofile(arg[1])
local win = WINDOWS
local archive = win and "C:/cache/mailpit-windows-arm64.zip" or "/cache/mailpit-linux-arm64.tar.gz"
local dir = win and "C:/packages/mailpit/1.34.1" or "/packages/mailpit/1.34.1"
local exe = win and "mailpit.exe" or "mailpit"
local files, commands, adds, removes = {}, {}, {}, {}
pkginfo = {
    install_file = function() return archive end,
    install_dir = function() return dir end,
    name = function() return "mailpit" end,
}
os.host = function() return win and "windows" or "linux" end
os.getenv = function() return nil end
os.isfile = function(p) return files[p] == true end
os.isdir = function() return false end
os.tryrm = function() end
os.mv = function(src, dst)
    assert(files[src], "cannot move missing file: " .. src)
    files[src], files[dst] = nil, true
end
fs = {mkdir_p = function() end}
log = {info = function() end}
system = {exec = function(cmd)
    commands[#commands + 1] = cmd
    if win then
        for _, name in ipairs({exe, "LICENSE", "README.md"}) do files[dir .. "/" .. name] = true end
    end
end}
xvm = {
    add = function(name, opt) adds[#adds + 1] = {name, opt} end,
    remove = function(name) removes[#removes + 1] = name end,
}
assert(not installed())
if not win then
    for _, name in ipairs({exe, "LICENSE", "README.md"}) do files["/cache/" .. name] = true end
end
assert(install() and installed())
assert(#commands == 1)
if win then
    assert(commands[1] == 'C:\\\\Windows\\\\System32\\\\tar.exe -xf "C:\\\\cache\\\\mailpit-windows-arm64.zip" -C "C:\\\\packages\\\\mailpit\\\\1.34.1"')
else
    assert(commands[1] == 'chmod +x "/packages/mailpit/1.34.1/mailpit"')
end
assert(config() and #adds == 1 and adds[1][1] == "mailpit" and adds[1][2].bindir == dir)
assert(uninstall() and #removes == 1 and removes[1] == "mailpit")
for _, name in ipairs({exe, "LICENSE", "README.md"}) do
    files[dir .. "/" .. name] = nil
    assert(not installed(), "installed() accepted missing " .. name)
    local ok, err = pcall(payload.require, {exe, "LICENSE", "README.md"})
    assert(not ok and tostring(err):find(name, 1, true))
    files[dir .. "/" .. name] = true
end
-- A successful extraction command that leaves no payload must fail installation.
files = {}
system.exec = function() end
assert(not pcall(install), "empty extraction accepted")
'''.replace("WINDOWS", "true" if windows else "false"))


@pytest.mark.isolation
def test_isolation():
    for assertion in (assert_no_exec_xvm, assert_no_bashrc_modification,
                      assert_no_direct_path_modification, assert_no_direct_pkg_manager,
                      assert_uses_new_api):
        assertion(str(RECIPE))
    source = RECIPE.read_text(encoding="utf-8")
    assert set(re.findall(r'import\("([^"]+)"\)', source)) <= {
        "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.system",
        "xim.libxpkg.xvm", "xim.pkgindex.payload",
    }
    assert not re.search(r"\b(?:path\.|os\.host\(|is_host\(|raise\(|core\.)", source)


@pytest.fixture(scope="module")
def isolated_client(tmp_path_factory):
    xlings = shutil.which("xlings")
    if not xlings:
        pytest.skip("xlings is unavailable")
    work = tmp_path_factory.mktemp("mailpit")
    home = work / "xlings"
    user_home = work / "home"
    user_home.mkdir()
    manager = home / "bin" / ("xlings.exe" if os.name == "nt" else "xlings")
    manager.parent.mkdir(parents=True)
    place_client(manager.parent.parent)
    xlings = str(manager)
    env = {k: v for k, v in os.environ.items()
           if not k.startswith(("MP_", "XLINGS_", "XVM_", "XIM_"))}
    env.update(XLINGS_HOME=str(home), HOME=str(user_home), USERPROFILE=str(user_home),
               XDG_CONFIG_HOME=str(work / "config"), XDG_DATA_HOME=str(work / "data"),
               XDG_CACHE_HOME=str(work / "cache"))
    env["PATH"] = str(manager.parent) + os.pathsep + env.get("PATH", "")

    def run(*args):
        result = subprocess.run([xlings, *args], env=env, cwd=work,
                                text=True, capture_output=True, timeout=180)
        assert result.returncode == 0, result.stdout + result.stderr
        return result.stdout + result.stderr

    run("self", "init", "--home", str(home), "--agent")
    added = run("config", "--add-xpkg", str(RECIPE))
    # A recipe identical to the published copy registers nothing ("identical
    # to xim:mailpit; nothing to add"); it answers as xim:mailpit instead of
    # local:mailpit (see tests/lib/platform_utils.under_test).
    target = under_test("mailpit", VERSION, home=str(home))
    namespace = target.split(":", 1)[0]
    local_recipe = "nothing to add" not in added
    shutil.copytree(ROOT / "libs", home / "data/xim-pkgindex-local/libs", dirs_exist_ok=True)
    archives = os.environ.get("MAILPIT_TEST_ARCHIVES")
    if archives:
        run("config", "--add-archives", archives)
    yield work, home, env, run
    if local_recipe:
        run("config", "--remove-xpkg", "mailpit")


@pytest.mark.index
def test_index_registration_and_search(isolated_client):
    _, home, _, run = isolated_client
    listed = run("config", "--list-xpkg")
    if "mailpit" not in listed:
        # The published xim:mailpit makes --add-xpkg a no-op ("identical ...
        # nothing to add"); visibility through the synced primary index is
        # the equivalent end state.
        assert (home / "data/xim-pkgindex/pkgs/m/mailpit.lua").is_file(), \
            "mailpit is neither a local recipe nor in the synced index"
    assert "mailpit" in run("search", "mailpit")


@pytest.fixture(scope="module")
def installed_mailpit(isolated_client):
    work, home, env, run = isolated_client
    exe = "mailpit.exe" if os.name == "nt" else "mailpit"
    target = under_test("mailpit", VERSION, home=str(home))
    namespace = target.split(":", 1)[0]
    try:
        run("install", target, "-y")
        payload_dir = home / "data/xpkgs" / f"{namespace}-x-mailpit" / VERSION
        assert all((payload_dir / f).is_file() for f in (exe, "LICENSE", "README.md"))
        shims = list((home / "subos").glob("*/bin/" + exe))
        assert shims, "installation did not create an xvm command shim"
        assert "mailpit" in run("list", "mailpit")
        yield work, env, shims[0]
    finally:
        run("remove", target, "-y")
        assert not (home / "data/xpkgs" / f"{namespace}-x-mailpit" / VERSION).exists()
        assert not list((home / "subos").glob("*/bin/" + exe)), "orphaned mailpit shim"
        for workspace in (home / "subos").glob("*/.xlings.json"):
            assert "mailpit" not in json.dumps(json.loads(workspace.read_text()).get("workspace"))
        assert "1 installed" not in run("list", "mailpit")


@pytest.mark.lifecycle
def test_installed_command_version(installed_mailpit):
    work, env, shim = installed_mailpit
    result = subprocess.run([str(shim), "version", "--no-release-check"], env=env,
                            cwd=work, text=True, capture_output=True, timeout=10)
    assert result.returncode == 0, result.stdout + result.stderr
    assert "v" + VERSION in result.stdout + result.stderr


@pytest.mark.verify
def test_loopback_smtp_capture_and_http_api(installed_mailpit):
    work, env, shim = installed_mailpit
    # Reserve ephemeral loopback ports together, then release immediately before spawn.
    with contextlib.ExitStack() as stack:
        listeners = [stack.enter_context(socket.socket()) for _ in range(2)]
        for listener in listeners:
            listener.bind(("127.0.0.1", 0))
        http_port, smtp_port = [listener.getsockname()[1] for listener in listeners]
    with (work / "mailpit.log").open("w+", encoding="utf-8") as log:
        process = subprocess.Popen([
            str(shim), "--listen", f"127.0.0.1:{http_port}", "--smtp", f"127.0.0.1:{smtp_port}",
            "--database", str(work / "mailpit.db"), "--disable-version-check", "--smtp-disable-rdns",
        ], cwd=work, env=env, stdout=log, stderr=subprocess.STDOUT)
        try:
            opener = build_opener(ProxyHandler({}))
            url = f"http://127.0.0.1:{http_port}/api/v1/messages"
            deadline = time.monotonic() + 15
            while True:
                assert process.poll() is None, "mailpit exited before API readiness"
                try:
                    with opener.open(url, timeout=1) as response:
                        assert json.load(response)["total"] == 0
                    break
                except (URLError, TimeoutError):
                    assert time.monotonic() < deadline, "mailpit API did not become ready"
                    time.sleep(0.1)
            message = EmailMessage()
            message["From"] = "sender@example.invalid"
            message["To"] = "recipient@example.invalid"
            message["Subject"] = "xim-mailpit-loopback-test"
            message.set_content("Captured locally; never relayed outside this process.")
            with smtplib.SMTP("127.0.0.1", smtp_port, timeout=5) as smtp:
                assert smtp.send_message(message) == {}
            with opener.open(url, timeout=5) as response:
                captured = json.load(response)
            assert captured["total"] == 1
            summary = captured["messages"][0]
            assert summary["Subject"] == message["Subject"]
            with opener.open(f"http://127.0.0.1:{http_port}/api/v1/message/{summary['ID']}", timeout=5) as response:
                detail = json.load(response)
            assert "Captured locally" in detail["Text"]
            assert detail["To"][0]["Address"] == "recipient@example.invalid"
        finally:
            process.terminate()
            try:
                process.wait(timeout=10)
            except subprocess.TimeoutExpired:
                process.kill()
                process.wait(timeout=5)
            log.seek(0)
            print(log.read())
