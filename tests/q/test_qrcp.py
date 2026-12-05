"""qrcp metadata, isolation, installed payload and loopback file transfer."""
import os
from pathlib import Path
import platform
import queue
import re
import shutil
import subprocess
import threading
import time
import urllib.request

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
from tests.lib.platform_utils import under_test, xlings_home, xpkgs_dir
from tests.lib.xpkg_parser import parse_xpkg

PKG = "qrcp"
PKG_FILE = "pkgs/q/qrcp.lua"
VERSION = "0.12.0"
REPO = Path(__file__).resolve().parents[2]
SUPPORTED = platform.system() in {"Linux", "Darwin", "Windows"} and platform.machine().lower() in {
    "x86_64", "amd64", "aarch64", "arm64",
}
native = pytest.mark.skipif(not SUPPORTED, reason="No upstream archive declared for this host")


def _xlings(*args):
    executable = shutil.which("xlings")
    assert executable, "xlings is required"
    result = subprocess.run(
        [executable, *args], capture_output=True, text=True, encoding="utf-8",
        errors="replace", timeout=60,
    )
    output = result.stdout + result.stderr
    assert result.returncode == 0 and "[error]" not in output.lower(), output
    return output


def _shim():
    subos = os.environ.get("XLINGS_TEST_SUBOS", "current")
    root = Path(xlings_home()) / "subos"
    bindir = root / subos / "bin"
    if not bindir.is_dir():
        bindir = root / "default" / "bin"
    shim = bindir / ("qrcp.exe" if os.name == "nt" else "qrcp")
    assert shim.is_file(), f"Missing installed qrcp shim: {shim}"
    return str(shim)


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
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)
        assert meta.spec == "2"


class TestIsolation:
    @pytest.mark.isolation
    def test_isolation(self, meta):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        imports = set(re.findall(r'import\("([^"]+)"\)', meta.raw_content))
        assert imports <= {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.xvm",
            "xim.pkgindex.payload", "xim.pkgindex.shell",
        }
        assert not re.search(
            r'\b(?:path\.|is_host\(|os\.(?:host|arch|curdir|execv)\(|raise\()',
            meta.raw_content,
        )


class TestIndex:
    @pytest.mark.index
    def test_register(self):
        _xlings("config", "--add-xpkg", str(REPO / PKG_FILE), "--agent")


@native
class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        _xlings("install", under_test(PKG), "--yes", "--agent")


@native
class TestVerify:
    @pytest.mark.verify
    def test_version_and_help(self):
        for args, expected in [
            (["version"], os.environ.get("XLINGS_TEST_VERSION", VERSION)),
            (["--help"], "Receive one or more files"),
        ]:
            result = subprocess.run(
                [_shim(), *args], capture_output=True, text=True,
                encoding="utf-8", errors="replace", check=True, timeout=10,
            )
            assert expected in result.stdout

    @pytest.mark.verify
    def test_payload(self):
        version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        roots = list(Path(xpkgs_dir()).glob(f"*-x-qrcp/{version}"))
        exe = "qrcp.exe" if os.name == "nt" else "qrcp"
        assert any(all((root / item).is_file() for item in (exe, "LICENSE", "README.md"))
                   for root in roots), f"Incomplete installed qrcp payload: {roots}"

    @pytest.mark.verify
    def test_loopback_file_transfer(self, tmp_path):
        # Explicit config and bind avoid interface prompts, LAN, browser and real user state.
        content = b"qrcp binary transfer\x00\xff\r\n" * 257
        source = tmp_path / "file with spaces.bin"
        source.write_bytes(content)
        config = tmp_path / "config.yml"
        config.write_text("{}\n", encoding="utf-8")
        env = {key: value for key, value in os.environ.items() if not key.startswith("QRCP_")}
        env["XDG_CONFIG_HOME"] = str(tmp_path)
        command = [
            _shim(), "--config", str(config), "--interface", "any",
            "--bind", "127.0.0.1", "--fqdn", "127.0.0.1", "--path", "package-smoke",
            "send", str(source),
        ]
        lines = queue.Queue()
        with subprocess.Popen(
            command, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT, text=True, encoding="utf-8", errors="replace",
            cwd=tmp_path, env=env,
        ) as process:
            def collect():
                for line in process.stdout:
                    lines.put(line)
                lines.put(None)

            reader = threading.Thread(target=collect, daemon=True)
            reader.start()
            try:
                deadline = time.monotonic() + 10
                output = []
                while True:
                    remaining = deadline - time.monotonic()
                    assert remaining > 0, "qrcp did not publish its loopback URL"
                    line = lines.get(timeout=remaining)
                    assert line is not None, "".join(output)
                    output.append(line)
                    match = re.search(r"http://127\.0\.0\.1:\d+/send/package-smoke", line)
                    if match:
                        break
                # A browser user agent exercises qrcp's one-transfer auto shutdown.
                request = urllib.request.Request(match.group(), headers={"User-Agent": "Mozilla/5.0"})
                opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
                with opener.open(request, timeout=5) as response:
                    assert response.status == 200
                    assert response.read() == content
                assert process.wait(timeout=10) == 0
            finally:
                if process.poll() is None:
                    process.kill()
                    process.wait(timeout=5)
                reader.join(timeout=2)
        assert source.read_bytes() == content
