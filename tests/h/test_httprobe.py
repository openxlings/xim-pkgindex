"""httprobe resources, isolation, and native loopback-only HTTP smoke tests."""
import http.server
import json
import os
from pathlib import Path
import platform
import re
import shutil
import subprocess
import threading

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

PKG = "httprobe"
PKG_FILE = "pkgs/h/httprobe.lua"
ROOT = Path(__file__).resolve().parents[2]
SUPPORTED = pytest.mark.skipif(
    platform.machine().lower() not in ("x86_64", "amd64"),
    reason="Upstream v0.2 has no ARM64 binaries",
)
RESOURCES = {
    "linux": ("linux", "tgz", "4a43ae3cb355c698b811f4ddf1da117ad215984a1187997deb41f89a5c5fff40"),
    "macosx": ("darwin", "tgz", "316369f0d109aa086eb1a9c9ac4bf17e1a7e53118a5774eb88a2872b8946276a"),
    "windows": ("windows", "zip", "f16baf121e6ac00584eb740da2e8179590ca9beb8970c4e3374224405c6b5989"),
}


def _xlings(*args):
    suffix = ".exe" if os.name == "nt" else ""
    binary = Path(xlings_home()) / "bin" / ("xlings" + suffix)
    command = str(binary) if binary.is_file() else shutil.which("xlings")
    assert command, "xlings is required for native checks"
    result = subprocess.run(
        [command, *args, "--agent"], capture_output=True, text=True,
        encoding="utf-8", errors="replace", timeout=180,
    )
    output = result.stdout + result.stderr
    assert result.returncode == 0 and "[error]" not in output.lower(), output
    return output


def _shim():
    suffix = ".exe" if os.name == "nt" else ""
    subos = os.environ.get("XLINGS_TEST_SUBOS", "default")
    return Path(xlings_home()) / "subos" / subos / "bin" / (PKG + suffix)


def _httprobe(*args, input=""):
    shim = _shim()
    assert shim.is_file(), f"Missing httprobe shim: {shim}"
    return subprocess.run(
        [str(shim), *args], input=input, capture_output=True, text=True,
        encoding="utf-8", check=True, timeout=15,
    )


class TestStatic:
    @pytest.mark.static
    def test_metadata(self):
        meta = parse_xpkg(PKG_FILE)
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)
        assert_no_typos(PKG_FILE)
        assert meta.name == PKG and meta.spec == "2"
        assert meta.programs == [PKG]

    @pytest.mark.static
    def test_release_resources(self):
        lua = shutil.which("lua5.4") or shutil.which("lua")
        if not lua:
            pytest.skip("Lua interpreter is unavailable")
        result = subprocess.run(
            [lua, "-", str(ROOT / PKG_FILE)], input=r'''
function import() end
dofile(arg[1])
assert(#package.archs == 1 and package.archs[1] == "x86_64")
assert(package.licenses[1] == "MIT")
assert(not package.xpm.freebsd)
for _, platform in ipairs({"linux", "macosx", "windows"}) do
    local entry = package.xpm[platform]
    assert(entry.latest.ref == "0.2")
    local hashes = entry[entry.latest.ref].sha256
    assert(not hashes.aarch64 and not hashes.arm64)
    local url = entry.source:gsub("%${version}", entry.latest.ref)
    print(platform .. " " .. url .. " " .. hashes.x86_64)
end
assert(package.xpm.linux.deps.runtime[1] == "xim:glibc@>=2.44.3")
''', capture_output=True, text=True, timeout=10,
        )
        assert result.returncode == 0, result.stdout + result.stderr
        actual = dict((p, (url, sha)) for p, url, sha in
                      (line.split() for line in result.stdout.splitlines()))
        expected = {
            p: (f"https://github.com/tomnomnom/httprobe/releases/download/v0.2/"
                f"httprobe-{os_name}-amd64-0.2.{ext}", sha)
            for p, (os_name, ext, sha) in RESOURCES.items()
        }
        assert actual == expected


class TestIsolation:
    @pytest.mark.isolation
    def test_subos_compliance(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        meta = parse_xpkg(PKG_FILE)
        assert all(module.startswith("xim.libxpkg.") or module == "xim.pkgindex.payload"
                   for module in meta.imports)
        assert not re.search(r"\b(?:path\.|os\.host\(|is_host\(|try\s*\{|raise\()", meta.raw_content)


class TestIndex:
    @pytest.mark.index
    def test_register_and_search(self):
        _xlings("config", "--add-xpkg", str(ROOT / PKG_FILE))
        local_index = Path(xlings_home()) / "data" / "xim-pkgindex-local"
        shutil.copytree(ROOT / "libs", local_index / "libs", dirs_exist_ok=True)
        output = _xlings("search", PKG)
        assert re.search(r"\b(?:local|xim):httprobe\b", output), output


@SUPPORTED
class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        _xlings("install", under_test(PKG, "0.2"), "-y")
        suffix = ".exe" if os.name == "nt" else ""
        payloads = list((Path(xlings_home()) / "data" / "xpkgs").glob(
            f"*-x-httprobe/0.2/httprobe{suffix}"))
        assert len(payloads) == 1 and payloads[0].stat().st_size > 0
        assert _shim().is_file()
        registry = _shim().parent.parent / ".xlings.json"
        workspace = json.loads(registry.read_text(encoding="utf-8"))["workspace"]
        node = workspace[PKG]
        assert node["active"] in node["installed"]
        assert node["active"] in ("0.2", "local:0.2")


@SUPPORTED
class TestVerify:
    @pytest.mark.verify
    def test_help_and_empty_input(self):
        result = _httprobe("-h")
        assert "skip the default probes" in result.stderr
        assert "add additional probe" in result.stderr
        result = _httprobe()
        assert result.stdout == "" and result.stderr == ""

    @pytest.mark.verify
    def test_loopback_http(self):
        class Handler(http.server.BaseHTTPRequestHandler):
            def do_GET(self):
                self.send_response(200)
                self.end_headers()
                self.wfile.write(b"httprobe-local-test\n")

            def log_message(self, *_):
                pass

        with http.server.ThreadingHTTPServer(("127.0.0.1", 0), Handler) as server:
            thread = threading.Thread(target=server.serve_forever, daemon=True)
            thread.start()
            try:
                port = server.server_address[1]
                result = _httprobe("-s", "-p", f"http:{port}", "-t", "2000", input="127.0.0.1\n")
                assert result.stdout.strip() == f"http://127.0.0.1:{port}"
                assert result.stderr == ""
            finally:
                server.shutdown()
                thread.join(timeout=5)


@SUPPORTED
class TestUninstall:
    @pytest.mark.lifecycle
    def test_remove(self):
        _xlings("remove", under_test(PKG, "0.2"), "-y")
        shim = _shim()
        assert not shim.exists() and not shim.is_symlink(), f"Leftover shim: {shim}"
        registry = shim.parent.parent / ".xlings.json"
        workspace = json.loads(registry.read_text(encoding="utf-8")).get("workspace") or {}
        assert PKG not in workspace
