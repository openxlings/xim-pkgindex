"""Official plow package and five-request, loopback-only HTTP benchmarks."""
import json
import os
import platform
import shutil
import subprocess
import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

import pytest

from tests.lib.assertions import (
    assert_no_bashrc_modification,
    assert_no_direct_path_modification,
    assert_no_direct_pkg_manager,
    assert_no_exec_xvm,
    assert_required_fields,
    assert_uses_new_api,
    assert_valid_spec,
    assert_valid_type,
)
from tests.lib.platform_utils import project_root, under_test
from tests.lib.xpkg_parser import parse_xpkg
from tests.lib.xvm_client import XvmClient

PKG = "plow"
PKG_FILE = "pkgs/p/plow.lua"
VERSION = "1.4.0"
ROOT = Path(project_root())
SUPPORTED = pytest.mark.skipif(
    platform.system() not in ("Linux", "Darwin", "Windows")
    or platform.machine().lower() not in ("x86_64", "amd64", "aarch64", "arm64"),
    reason="Official plow archives support Linux/macOS/Windows x86_64 and aarch64",
)


@pytest.mark.static
def test_metadata():
    meta = parse_xpkg(PKG_FILE)
    assert_required_fields(meta)
    assert_valid_spec(meta)
    assert_valid_type(meta)
    assert meta.spec == "2"
    assert meta.name == PKG
    assert meta.programs == [PKG]
    assert set(meta.platforms) == {"linux", "macosx", "windows"}
    assert meta.has_installed and meta.has_install and meta.has_config and meta.has_uninstall
    assert meta.has_xvm_enable
    assert all(name.startswith(("xim.libxpkg.", "xim.pkgindex.")) for name in meta.imports)


@pytest.mark.isolation
@pytest.mark.parametrize("check", [
    assert_no_exec_xvm,
    assert_no_bashrc_modification,
    assert_no_direct_path_modification,
    assert_no_direct_pkg_manager,
    assert_uses_new_api,
])
def test_subos_isolation(check):
    check(PKG_FILE)


def run(argv, timeout=45):
    return subprocess.run(
        [str(arg) for arg in argv], capture_output=True, text=True,
        encoding="utf-8", timeout=timeout, env=os.environ.copy(),
    )


@pytest.fixture(scope="module")
def isolated_home(tmp_path_factory):
    home = tmp_path_factory.mktemp("plow-xlings-home")
    executable = shutil.which("xlings")
    assert executable, "xlings is required for native package verification"
    suffix = ".exe" if os.name == "nt" else ""
    (home / "bin").mkdir()
    client = home / "bin" / ("xlings" + suffix)
    shutil.copy2(executable, client)
    bindir = home / "subos" / "default" / "bin"
    with pytest.MonkeyPatch.context() as patch:
        for key in list(os.environ):
            if key.startswith(("XLINGS_", "XVM_", "XIM_", "PLOW_")):
                patch.delenv(key)
        patch.setenv("XLINGS_HOME", str(home))
        patch.setenv("XLINGS_TEST_SUBOS", "default")
        patch.setenv("XLINGS_ACTIVE_SUBOS", "default")
        patch.setenv("XLINGS_BIN", str(bindir))
        patch.setenv("XLINGS_SUBOS_LIB", str(bindir.parent / "lib"))
        patch.setenv("XLINGS_SUBOS_LIBS", str(bindir.parent / "lib"))
        patch.setenv("PATH", str(home / "bin") + os.pathsep + os.environ["PATH"])
        for variable, directory in (
            ("HOME", "home"), ("USERPROFILE", "home"), ("XDG_CONFIG_HOME", "config"),
            ("XDG_CACHE_HOME", "cache"), ("XDG_DATA_HOME", "data-home"), ("XDG_STATE_HOME", "state"),
        ):
            (home / directory).mkdir(exist_ok=True)
            patch.setenv(variable, str(home / directory))
        result = run([client, "self", "init"])
        assert result.returncode == 0, result.stdout + result.stderr
        for index in ("xim-pkgindex", "xim-pkgindex-local"):
            shutil.copytree(ROOT / "libs", home / "data" / index / "libs", dirs_exist_ok=True)
        result = run([client, "config", "--add-xpkg", ROOT / PKG_FILE])
        assert result.returncode == 0, result.stdout + result.stderr
        # A recipe identical to the published copy registers no local overlay
        # ("nothing to add"), and `--remove-xpkg` then finds nothing to remove.
        overlay = home / "data" / "xim-pkgindex-local" / PKG_FILE
        try:
            yield home, client
        finally:
            if overlay.is_file():
                result = run([client, "config", "--remove-xpkg", PKG])
                assert result.returncode == 0, result.stdout + result.stderr
                assert not overlay.exists()


@SUPPORTED
@pytest.mark.index
def test_register_and_search(isolated_home):
    home, client = isolated_home
    result = run([client, "search", under_test(PKG, home=str(home)), "--agent"])
    assert result.returncode == 0, result.stdout + result.stderr
    assert PKG in result.stdout


@pytest.fixture(scope="module")
def installed_plow(isolated_home):
    home, client = isolated_home
    target = under_test(PKG, VERSION, home=str(home))
    result = run([client, "install", target, "-y"], timeout=360)
    assert result.returncode == 0, result.stdout + result.stderr
    suffix = ".exe" if os.name == "nt" else ""
    binary = home / "subos" / "default" / "bin" / (PKG + suffix)
    namespace = target.split(":", 1)[0]
    package_dir = home / "data" / "xpkgs" / (namespace + "-x-" + PKG) / VERSION
    try:
        assert binary.is_file(), f"Missing xvm shim: {binary}\n{result.stdout}{result.stderr}"
        assert binary.resolve().is_relative_to(home), "Shim escapes the isolated home"
        assert XvmClient.is_registered(PKG)
        for filename in (PKG + suffix, "LICENSE", "README.md"):
            assert (package_dir / filename).is_file(), f"Missing payload: {filename}"
        yield binary
    finally:
        result = run([client, "remove", target, "-y"], timeout=120)
        assert result.returncode == 0, result.stdout + result.stderr
        assert not package_dir.exists(), "Uninstall left the payload"
        assert not binary.exists() and not binary.is_symlink(), "Uninstall left the shim"
        assert not XvmClient.is_registered(PKG), "Uninstall left the xvm registration"


@SUPPORTED
@pytest.mark.lifecycle
def test_version(installed_plow):
    result = run([installed_plow, "--version"], timeout=10)
    assert result.returncode == 0, result.stdout + result.stderr
    assert result.stdout.strip() == VERSION


@SUPPORTED
@pytest.mark.lifecycle
def test_help(installed_plow):
    result = run([installed_plow, "--help"], timeout=10)
    # The upstream kingpin CLI prints help successfully with exit status 1.
    assert result.returncode == 1, result.stdout + result.stderr
    output = result.stdout + result.stderr
    assert "HTTP benchmarking tool" in output
    assert "--requests" in output and "--listen" in output


@SUPPORTED
@pytest.mark.verify
@pytest.mark.parametrize("method", ["GET", "POST"])
def test_bounded_loopback_http(installed_plow, method):
    received = []
    body = b'{"message":"plow-offline-test"}' if method == "POST" else b""

    class Handler(BaseHTTPRequestHandler):
        def handle_request(self):
            length = int(self.headers.get("Content-Length", "0"))
            received.append((self.command, self.path, self.rfile.read(length)))
            self.send_response(200)
            self.send_header("Content-Length", "2")
            self.end_headers()
            self.wfile.write(b"OK")

        do_GET = handle_request
        do_POST = handle_request

        def log_message(self, *_args):
            pass

    server = ThreadingHTTPServer(("127.0.0.1", 0), Handler)
    thread = threading.Thread(target=server.serve_forever)
    thread.start()
    try:
        argv = [
            installed_plow, f"http://127.0.0.1:{server.server_port}/plow-check",
            "--requests=5", "--concurrency=1", "--rate=5", "--duration=2s",
            "--timeout=1s", "--interval=0", "--json", "--listen=", "--method=" + method,
        ]
        if body:
            argv += ["--body=" + body.decode(), "--content=application/json"]
        result = run(argv, timeout=10)
        assert result.returncode == 0, result.stdout + result.stderr
        report = json.loads(result.stdout)
        assert report["Summary"]["Count"] == 5
        assert report["Summary"]["Counts"] == {"2xx": 5}
        assert received == [(method, "/plow-check", body)] * 5
        assert "charts is listening" not in result.stderr
    finally:
        server.shutdown()
        server.server_close()
        thread.join(timeout=2)
        assert not thread.is_alive(), "Loopback server did not stop"
