"""Gotify metadata, isolated lifecycle, and a temporary SQLite-backed HTTP server."""
import json
import os
from pathlib import Path
import re
import shutil
import socket
import sqlite3
import subprocess
import time
from urllib.error import URLError
from urllib.request import build_opener, ProxyHandler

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
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "gotify"
PKG_FILE = "pkgs/g/gotify.lua"
VERSION = "3.1.1"
ROOT = Path(__file__).resolve().parents[2]


def _xlings(*args):
    suffix = ".exe" if os.name == "nt" else ""
    binary = Path(xlings_home()) / "bin" / ("xlings" + suffix)
    command = str(binary) if binary.is_file() else shutil.which("xlings")
    assert command, "xlings is required"
    result = subprocess.run(
        [command, *args], capture_output=True, text=True,
        encoding="utf-8", errors="replace", timeout=180,
    )
    output = result.stdout + result.stderr
    assert result.returncode == 0 and "[error]" not in output.lower(), output
    return output


def _shim():
    suffix = ".exe" if os.name == "nt" else ""
    base = Path(xlings_home()) / "subos"
    subos = os.environ.get("XLINGS_TEST_SUBOS", "current")
    bindir = base / subos / "bin"
    if not bindir.is_dir() and subos == "current":
        bindir = base / "default" / "bin"
    shim = bindir / (PKG + suffix)
    assert shim.is_file(), f"Missing installed shim: {shim}"
    return shim


@pytest.mark.static
@pytest.mark.parametrize("check", [
    assert_required_fields, assert_valid_spec, assert_valid_type,
    assert_config_registers_package_name, assert_valid_xvm_node_kinds,
])
def test_metadata(check):
    check(parse_xpkg(PKG_FILE))


@pytest.mark.static
def test_spelling():
    assert_no_typos(PKG_FILE)


@pytest.mark.static
def test_resource_matrix():
    lua = shutil.which("lua5.4") or shutil.which("lua")
    assert lua, "Lua is required to validate resource declarations"
    result = subprocess.run([lua, "-", str(ROOT / PKG_FILE)], input=r'''
import = function() end
dofile(arg[1])
assert(package.spec == "2")
assert(package.licenses[1] == "MIT" and package.licenses[2] == "CC-BY-4.0")
assert(package.xpm.macosx == nil)
assert(package.xpm.windows["3.1.1"].sha256.aarch64 == nil)
local auto = package.extensions.autoupdate
assert(auto.source == "https://github.com/gotify/server/releases")
for _, platform in ipairs({"linux", "windows"}) do
    local p = package.xpm[platform]
    local v = p.latest.ref
    local entry = p[v]
    for arch, hash in pairs(entry.sha256) do
        assert(#hash == 64 and hash:match("^%x+$"))
        local actual = p.source:gsub("%${version}", v):gsub("%${arch_alias}", entry.arch_alias[arch])
        local future = auto.resources.GLOBAL.url[platform][arch]:gsub("%${tag}", "v" .. v)
        assert(actual == future)
    end
end
''', capture_output=True, text=True, timeout=10)
    assert result.returncode == 0, result.stdout + result.stderr


@pytest.mark.isolation
@pytest.mark.parametrize("check", [
    assert_no_exec_xvm, assert_no_bashrc_modification,
    assert_no_direct_path_modification, assert_uses_new_api,
    assert_no_direct_pkg_manager,
])
def test_isolation(check):
    check(PKG_FILE)


@pytest.mark.isolation
def test_portable_hooks():
    source = (ROOT / PKG_FILE).read_text(encoding="utf-8")
    assert set(re.findall(r'import\("([^"]+)"\)', source)) <= {
        "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.xvm",
        "xim.pkgindex.payload", "xim.pkgindex.shell",
    }
    assert not re.search(r'\b(?:path\.|is_host\(|os\.(?:host|arch|curdir|execv|exists|files)\(|raise\()', source)


@pytest.mark.index
def test_register():
    _xlings("config", "--add-xpkg", str(ROOT / PKG_FILE), "--agent")


@pytest.mark.lifecycle
def test_install():
    _xlings("install", under_test(PKG), "--yes", "--agent")
    _shim()


@pytest.mark.verify
def test_version_and_help_leave_no_data(tmp_path):
    expected = os.environ.get("XLINGS_TEST_VERSION", VERSION)
    for args, text in [(["version"], expected), (["--help"], "migrate-config")]:
        result = subprocess.run(
            [str(_shim()), *args], cwd=tmp_path, capture_output=True,
            text=True, encoding="utf-8", errors="replace", timeout=15,
        )
        assert result.returncode == 0, result.stdout + result.stderr
        assert text in result.stdout + result.stderr
    assert not list(tmp_path.iterdir()), "Informational commands must not create server data"


@pytest.mark.verify
def test_temporary_sqlite_and_embedded_ui(tmp_path):
    # Bind to loopback only; all SQLite/images/plugin state stays in tmp_path.
    with socket.socket() as sock:
        sock.bind(("127.0.0.1", 0))
        port = sock.getsockname()[1]
    env = {k: v for k, v in os.environ.items() if not k.startswith("GOTIFY_")}
    env.update({
        "GOTIFY_SERVER_LISTENADDR": "127.0.0.1",
        "GOTIFY_SERVER_PORT": str(port),
        "GOTIFY_DATABASE_CONNECTION": str(tmp_path / "gotify.db"),
        "GOTIFY_UPLOADEDIMAGESDIR": str(tmp_path / "images"),
        "GOTIFY_PLUGINSDIR": str(tmp_path / "plugins"),
        "GOTIFY_DEFAULTUSER_PASS": "isolated-test-password",
        "GOTIFY_PASSSTRENGTH": "4",
    })
    opener = build_opener(ProxyHandler({}))
    base = f"http://127.0.0.1:{port}"
    with (tmp_path / "server.log").open("w+", encoding="utf-8") as log:
        proc = subprocess.Popen(
            [str(_shim()), "serve"], cwd=tmp_path, env=env,
            stdout=log, stderr=subprocess.STDOUT,
        )
        try:
            deadline = time.monotonic() + 15
            while True:
                assert proc.poll() is None, "Gotify exited before serving HTTP"
                try:
                    with opener.open(base + "/health", timeout=1) as response:
                        health = json.load(response)
                    break
                except URLError:
                    assert time.monotonic() < deadline, "Gotify did not become ready"
                    time.sleep(0.1)
            assert health == {"health": "green", "database": "green"}
            with opener.open(base + "/version", timeout=3) as response:
                assert json.load(response)["version"] == os.environ.get("XLINGS_TEST_VERSION", VERSION)
            with opener.open(base + "/", timeout=3) as response:
                html = response.read().decode("utf-8")
                assert "text/html" in response.headers["Content-Type"]
            assert "gotify" in html.lower()
            static = re.search(r'(?:src|href)="(\.?/static/[^\"]+\.(?:js|css))"', html)
            assert static, "Embedded UI must reference its built JS/CSS"
            with opener.open(base + "/" + static[1].lstrip("./"), timeout=3) as response:
                assert response.status == 200 and response.read(1)
            with sqlite3.connect(tmp_path / "gotify.db") as db:
                assert db.execute("SELECT count(*) FROM users").fetchone()[0] == 1
        except Exception:
            log.seek(0)
            print(log.read())
            raise
        finally:
            if os.name == "nt" and proc.poll() is None:
                # xvm's Windows shim waits on a child; terminating the shim
                # alone leaves the actual HTTP server running.
                subprocess.run(
                    ["taskkill", "/PID", str(proc.pid), "/T", "/F"],
                    check=True, capture_output=True, timeout=10,
                )
            else:
                proc.terminate()
            try:
                proc.wait(timeout=5)
            except subprocess.TimeoutExpired:
                proc.kill()
                proc.wait(timeout=5)
            with socket.socket() as sock:
                sock.settimeout(1)
                assert sock.connect_ex(("127.0.0.1", port)) != 0, "Temporary server survived cleanup"
