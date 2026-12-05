"""Semaphore community payload, isolation, and temporary SQLite/API smoke tests."""
import base64
import http.cookiejar
import json
import os
from pathlib import Path
import re
import shutil
import socket
import subprocess
import time
import urllib.error
import urllib.request

import pytest

from tests.lib.assertions import (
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
    assert_xim_add_succeeds,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG_FILE = "pkgs/s/semaphore.lua"
VERSION = "2.20.23"


def _lua(script):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    assert lua, "Lua is required for recipe contract tests"
    result = subprocess.run(
        [lua, "-", PKG_FILE], input=script, text=True, capture_output=True, timeout=10
    )
    assert result.returncode == 0, result.stdout + result.stderr


def _home():
    assert os.environ.get("XLINGS_HOME"), "Use a throwaway XLINGS_HOME for runtime tests"
    home = Path(xlings_home()).resolve()
    if os.environ.get("GITHUB_ACTIONS") != "true":
        assert home != (Path.home() / ".xlings").resolve(), "Do not use the developer's xlings home"
    for key in ("XLINGS_BIN", "XLINGS_SUBOS_LIB", "XLINGS_SUBOS_LIBS"):
        if os.environ.get(key):
            for value in os.environ[key].split(os.pathsep):
                assert Path(value).resolve().is_relative_to(home), f"{key} must stay in the isolated home"
    return home


def _shim():
    base = _home() / "subos"
    suffix = ".exe" if os.name == "nt" else ""
    for name in (os.environ.get("XLINGS_TEST_SUBOS", "current"), "default"):
        path = base / name / "bin" / ("semaphore" + suffix)
        if path.is_file():
            return path
    raise AssertionError("Installed Semaphore shim is missing from the isolated SubOS")


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_metadata(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_no_typos(PKG_FILE)
        assert set(meta.platforms) == {"linux", "macosx", "windows"}

    @pytest.mark.static
    def test_community_resources_and_autoupdate(self):
        _lua('''
import = function() end
dofile(arg[1])
assert(package.spec == "2" and package.name == "semaphore")
assert(package.licenses[1] == "MIT")
assert(package.programs[1] == "semaphore" and #package.programs == 1)
assert(package.xvm_enable == true)
assert(package.archs[1] == "x86_64" and package.archs[2] == "aarch64")
local auto = package.extensions.autoupdate
assert(auto.source == "https://github.com/semaphoreui/semaphore/releases")
assert(auto.resources.CN == nil, "Do not invent a regional mirror")
for _, platform in ipairs({"linux", "macosx", "windows"}) do
    local section = assert(package.xpm[platform])
    assert(section.latest.ref == "2.20.23")
    local version = assert(section["2.20.23"])
    assert(section.deps == nil, "Task executors are not server dependencies")
    for _, arch in ipairs({"x86_64", "aarch64"}) do
        local hash = assert(version.sha256[arch])
        assert(#hash == 64 and hash:match("^%x+$"))
        local url = section.source:gsub("%${version}", "2.20.23")
            :gsub("%${arch_alias}", version.arch_alias[arch])
        local update = auto.resources.GLOBAL.url[platform][arch]
            :gsub("%${tag}", "v2.20.23"):gsub("%${version}", "2.20.23")
        assert(url == update and url:find("/semaphore_community_", 1, true))
        assert(url:match(platform == "windows" and "%.zip$" or "%.tar%.gz$"))
    end
end
''')

    @pytest.mark.static
    @pytest.mark.parametrize("windows", [False, True])
    def test_payload_and_registration_contract(self, windows):
        _lua('''
import = function() end
dofile(arg[1])
local windows = WINDOWS
local exe = windows and "semaphore.exe" or "semaphore"
local archive = "semaphore_community_2.20.23_" ..
    (windows and "windows_amd64.zip" or "linux_amd64.tar.gz")
os.getenv = function(key) if key == "OS" and windows then return "Windows_NT" end end
local files = {}
local unpacked, registered, removed
pkginfo = {
    install_file = function() return "/cache/" .. archive end,
    install_dir = function() return "/isolated/semaphore" end,
}
os.isfile = function(path) return files[path:match("([^/]+)$")] == true end
os.tryrm = function(path) assert(path == "/isolated/semaphore") end
os.mv = function(src, dst)
    local file = src:match("([^/]+)$")
    assert(src == "/cache/" .. file and dst == "/isolated/semaphore/" .. file)
    assert(files[file])
end
fs = {mkdir_p = function(path) assert(path == "/isolated/semaphore"); unpacked = true end}
payload = {
    present = function(required)
        for _, f in ipairs(required) do if not files[f] then return false end end
        return true
    end,
    unpack = function(opt)
        assert(windows and opt.strip == nil and opt.extracted == nil, "Community ZIPs are flat")
        unpacked = true
    end,
    require = function(required)
        assert(unpacked)
        for _, f in ipairs(required) do assert(files[f], "missing " .. f) end
        return true
    end,
}
xvm = {
    add = function(name, opt)
        assert(name == "semaphore" and opt.bindir == "/isolated/semaphore")
        registered = true
    end,
    remove = function(name) assert(name == "semaphore"); removed = true end,
}
assert(not installed())
files[exe] = true
assert(not installed(), "The license must not be omitted")
local ok, err = pcall(install)
assert(not ok and tostring(err):find("missing LICENSE", 1, true))
files.LICENSE = true
assert(installed() and install() and config() and uninstall())
assert(registered and removed)
'''.replace("WINDOWS", "true" if windows else "false"))


class TestIsolation:
    @pytest.mark.isolation
    def test_no_host_mutations(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        source = Path(PKG_FILE).read_text(encoding="utf-8")
        assert set(re.findall(r'import\("([^"]+)"\)', source)) == {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.xvm", "xim.pkgindex.payload"
        }
        assert not re.search(r"\b(?:path\.|os\.host\(|os\.exec\(|system\.exec\(|raise\()", source)


class TestIndex:
    @pytest.mark.index
    def test_registration(self):
        _home()
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        _home()
        assert_install_succeeds(under_test("semaphore", os.environ.get("XLINGS_TEST_VERSION", VERSION)))
        assert _shim().is_file()


class TestVerify:
    @pytest.mark.verify
    def test_version_and_owned_registration(self):
        shim = _shim()
        result = subprocess.run([str(shim), "version"], capture_output=True, text=True, timeout=10)
        assert result.returncode == 0, result.stdout + result.stderr
        assert os.environ.get("XLINGS_TEST_VERSION", VERSION) in result.stdout
        registry = json.loads((shim.parent.parent / ".xlings.json").read_text(encoding="utf-8"))
        node = registry["workspace"]["semaphore"]
        assert node["active"] in node["installed"]
        payloads = list((_home() / "data" / "xpkgs").glob("*-x-semaphore/*/LICENSE"))
        assert payloads, "The installed community license is missing"
        assert any("MIT" in path.read_text(encoding="utf-8") for path in payloads)

    @pytest.mark.verify
    def test_temporary_sqlite_and_loopback_api(self, tmp_path):
        shim = _shim()
        env = {key: value for key, value in os.environ.items() if not key.startswith("SEMAPHORE_")}
        env.update(HOME=str(tmp_path), USERPROFILE=str(tmp_path))
        with socket.socket() as probe:
            probe.bind(("127.0.0.1", 0))
            port = probe.getsockname()[1]
        config = tmp_path / "config.json"
        database = tmp_path / "database.sqlite"
        config.write_text(json.dumps({
            "dialect": "sqlite", "sqlite": {"host": str(database)},
            "interface": "127.0.0.1", "port": str(port),
            "tmp_path": str(tmp_path / "tasks"),
            "cookie_hash": base64.b64encode(os.urandom(32)).decode(),
            "cookie_encryption": base64.b64encode(os.urandom(32)).decode(),
            "access_key_encryption": base64.b64encode(os.urandom(32)).decode(),
        }), encoding="utf-8")

        def command(*args):
            result = subprocess.run(
                [str(shim), "--config", str(config), *args], env=env, cwd=tmp_path,
                capture_output=True, text=True, encoding="utf-8", timeout=15,
            )
            assert result.returncode == 0, result.stdout + result.stderr
            return result.stdout + result.stderr

        command("migrate")
        assert database.is_file(), "SQLite initialization did not create its database"
        password = base64.b64encode(os.urandom(24)).decode()
        command("users", "add", "--admin", "--login", "xpkg-smoke", "--name", "Package Smoke",
                "--email", "xpkg@example.invalid", "--password", password)
        assert "xpkg-smoke" in command("users", "list")
        opener = urllib.request.build_opener(
            urllib.request.ProxyHandler({}),
            urllib.request.HTTPCookieProcessor(http.cookiejar.CookieJar()),
        )
        base = f"http://127.0.0.1:{port}"
        with (tmp_path / "server.log").open("w+", encoding="utf-8") as log:
            proc = subprocess.Popen(
                [str(shim), "--config", str(config), "server"], env=env, cwd=tmp_path,
                stdout=log, stderr=subprocess.STDOUT,
            )
            try:
                deadline = time.monotonic() + 10
                while time.monotonic() < deadline:
                    assert proc.poll() is None, "Semaphore exited: " + (tmp_path / "server.log").read_text()
                    try:
                        with opener.open(base + "/api/ping", timeout=0.5) as response:
                            assert response.read().strip() == b"pong"
                        break
                    except (OSError, urllib.error.URLError):
                        time.sleep(0.05)
                else:
                    pytest.fail("Semaphore did not become ready: " + (tmp_path / "server.log").read_text())
                with opener.open(base + "/", timeout=2) as response:
                    assert b"<html" in response.read().lower(), "Embedded web UI is missing"
                request = urllib.request.Request(
                    base + "/api/auth/login",
                    data=json.dumps({"auth": "xpkg-smoke", "password": password}).encode(),
                    headers={"Content-Type": "application/json"},
                )
                with opener.open(request, timeout=2) as response:
                    assert response.status in (200, 204)
                with opener.open(base + "/api/info", timeout=2) as response:
                    assert isinstance(json.load(response), dict), "Authenticated API did not return system info"
            finally:
                proc.terminate()
                try:
                    proc.wait(timeout=5)
                except subprocess.TimeoutExpired:
                    proc.kill()
                    proc.wait(timeout=5)
