"""Fortio's portable payload, embedded UI and loopback-only load testing."""
import json
import os
from pathlib import Path
import re
import shutil
import socket
import subprocess
import time
import urllib.request

import pytest

from tests.lib.assertions import (
    assert_config_registers_package_name, assert_no_bashrc_modification,
    assert_no_direct_path_modification, assert_no_direct_pkg_manager,
    assert_no_exec_xvm, assert_no_typos, assert_required_fields,
    assert_uses_new_api, assert_valid_spec, assert_valid_type,
    assert_valid_xvm_node_kinds,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "fortio"
PKG_FILE = "pkgs/f/fortio.lua"
VERSION = "1.77.0"
REPO = Path(__file__).resolve().parents[2]


def _xlings(*args):
    binary = Path(xlings_home()) / "bin" / ("xlings.exe" if os.name == "nt" else "xlings")
    command = str(binary) if binary.is_file() else shutil.which("xlings")
    assert command, "xlings is required"
    result = subprocess.run([command, *args], capture_output=True, text=True,
                            encoding="utf-8", errors="replace", timeout=180)
    output = result.stdout + result.stderr
    assert result.returncode == 0 and "[error]" not in output.lower(), output
    return output


def _shim():
    suffix = ".exe" if os.name == "nt" else ""
    root = Path(xlings_home()) / "subos"
    for subos in (os.environ.get("XLINGS_TEST_SUBOS", "current"), "default"):
        shim = root / subos / "bin" / (PKG + suffix)
        if shim.is_file():
            return shim
    pytest.fail("Fortio shim is missing")


@pytest.mark.static
def test_metadata_and_matrix():
    meta = parse_xpkg(PKG_FILE)
    assert_required_fields(meta)
    assert_valid_spec(meta)
    assert meta.spec == "2"
    assert_valid_type(meta)
    assert_no_typos(PKG_FILE)
    assert_valid_xvm_node_kinds(meta)
    assert_config_registers_package_name(meta)
    assert set(meta.platforms) == {"linux", "windows"}
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter is unavailable")
    subprocess.run([lua, "-", PKG_FILE], input=r'''
import = function() end
dofile(arg[1])
assert(package.licenses[1] == "Apache-2.0")
assert(package.programs[1] == "fortio" and package.xvm_enable)
local auto = package.extensions.autoupdate
assert(auto.source == "https://github.com/fortio/fortio/releases")
assert(auto.resources.GLOBAL.required)
assert(auto.resources.CN == nil)
local count = 0
for plat, arches in pairs({linux = {x86_64 = "amd64", aarch64 = "arm64"}, windows = {x86_64 = "amd64"}}) do
    local section = package.xpm[plat]
    assert(section.latest.ref == "1.77.0")
    local entry = section[section.latest.ref]
    for arch, alias in pairs(arches) do
        local hash = entry.sha256[arch]
        assert(#hash == 64 and hash:match("^[0-9a-f]+$"))
        local source = section.source:gsub("%${version}", "1.77.0"):gsub("%${arch_alias}", alias)
        local update = auto.resources.GLOBAL.url[plat][arch]:gsub("%${tag}", "v1.77.0"):gsub("%${version}", "1.77.0")
        assert(source == update)
        count = count + 1
    end
    for arch in pairs(entry.sha256) do assert(arches[arch]) end
end
assert(count == 3)
assert(package.xpm.macosx == nil and auto.resources.GLOBAL.url.macosx == nil)
''', text=True, capture_output=True, check=True, cwd=REPO)


@pytest.mark.isolation
def test_isolation():
    assert_no_exec_xvm(PKG_FILE)
    assert_no_bashrc_modification(PKG_FILE)
    assert_no_direct_path_modification(PKG_FILE)
    assert_no_direct_pkg_manager(PKG_FILE)
    assert_uses_new_api(PKG_FILE)
    src = (REPO / PKG_FILE).read_text()
    assert set(re.findall(r'import\("([^"]+)"\)', src)) <= {
        "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.system",
        "xim.libxpkg.xvm", "xim.pkgindex.payload",
    }
    assert not re.search(r'\b(?:path\.|os\.host\(|is_host\(|raise\()', src)


@pytest.mark.index
def test_register():
    _xlings("config", "--add-xpkg", str(REPO / PKG_FILE))


@pytest.mark.lifecycle
def test_install():
    _xlings("install", under_test(PKG, os.environ.get("XLINGS_TEST_VERSION", VERSION)), "--yes")
    _shim()
    roots = list((Path(xlings_home()) / "data" / "xpkgs").glob("*-x-fortio/*"))
    assert any((root / "fortio.exe").is_file() if os.name == "nt" else
               (root / "usr/bin/fortio").is_file() and
               (root / "usr/share/man/man1/fortio.1").is_file() for root in roots)


@pytest.mark.verify
def test_version():
    result = subprocess.run([str(_shim()), "version"], capture_output=True,
                            text=True, check=True, timeout=15)
    assert result.stdout.strip() == os.environ.get("XLINGS_TEST_VERSION", VERSION)


@pytest.mark.verify
def test_embedded_ui_and_loopback_load(tmp_path):
    """No extra resources or service startup: report mode exists only in this test."""
    with socket.socket() as sock:
        sock.bind(("127.0.0.1", 0))
        port = sock.getsockname()[1]
    base = f"http://127.0.0.1:{port}/"
    opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
    exe = str(_shim())
    version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
    with (tmp_path / "report.log").open("w+") as log:
        process = subprocess.Popen([exe, "report", "-http-port", f"127.0.0.1:{port}",
                                    "-data-dir", str(tmp_path)], cwd=tmp_path,
                                   stdout=log, stderr=log)
        try:
            deadline = time.monotonic() + 10
            while True:
                try:
                    with opener.open(base, timeout=1) as response:
                        html = response.read().decode()
                    break
                except OSError:
                    if process.poll() is not None or time.monotonic() >= deadline:
                        log.seek(0)
                        pytest.fail("Fortio report server failed: " + log.read())
                    time.sleep(0.05)
            assert version in html and "Chart.min.js" in html
            for asset, marker in (("css/fortio.css", b"{"),
                                  ("js/Chart.min.js", b"Chart"),
                                  ("img/fortio-logo-gradient-no-bg.svg", b"<svg")):
                with opener.open(base + version + "/static/" + asset, timeout=3) as response:
                    body = response.read()
                assert marker in body and not body.startswith(b"<!DOCTYPE"), asset
            output = tmp_path / "load.json"
            result = subprocess.run([exe, "load", "-n", "4", "-c", "1", "-qps", "0",
                                     "-json", str(output),
                                     base + version + "/static/css/fortio.css"],
                                    capture_output=True, text=True, timeout=15)
            assert result.returncode == 0, result.stdout + result.stderr
            data = json.loads(output.read_text())
            assert data["DurationHistogram"]["Count"] == 4
            assert data["RetCodes"] == {"200": 4}
        finally:
            process.terminate()
            try:
                process.wait(timeout=5)
            except subprocess.TimeoutExpired:
                process.kill()
                process.wait(timeout=5)
