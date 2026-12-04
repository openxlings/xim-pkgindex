"""Official web payload, isolated routing, embedded UI and loopback downloads."""
import functools
import http.server
import json
import os
from pathlib import Path
import platform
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
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "gopeed"
PKG_FILE = "pkgs/g/gopeed.lua"
ROOT = Path(__file__).resolve().parents[2]


def run_xlings(*args):
    binary = shutil.which("xlings")
    assert binary, "xlings is required"
    result = subprocess.run([binary, *args, "--agent"], text=True,
                            capture_output=True, timeout=180)
    output = result.stdout + result.stderr
    assert result.returncode == 0, output
    assert "[error]" not in output.lower(), output
    return output


def executable():
    suffix = ".exe" if os.name == "nt" else ""
    for subos in (os.environ.get("XLINGS_TEST_SUBOS", "current"), "default"):
        candidate = Path(xlings_home()) / "subos" / subos / "bin" / (PKG + suffix)
        if candidate.is_file():
            return candidate
    pytest.fail("Missing installed gopeed shim")


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_metadata(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)
        assert_no_typos(PKG_FILE)
        assert meta.spec == "2"
        assert meta.programs == [PKG]
        assert set(meta.platforms) == {"linux", "macosx", "windows"}


class TestIsolation:
    @pytest.mark.isolation
    def test_subos_only(self, meta):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        assert all(i.startswith("xim.libxpkg.") or i in {
            "xim.pkgindex.payload", "xim.pkgindex.shell"
        } for i in meta.imports)
        assert not re.search(r"\b(?:path\.|os\.host\(|is_host\(|raise\(|try\s*\{)",
                             meta.raw_content)


class TestIndex:
    @pytest.mark.index
    def test_register_and_search(self):
        run_xlings("config", "--add-xpkg", str(ROOT / PKG_FILE))
        assert PKG in run_xlings("search", under_test(PKG))


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        run_xlings("install", under_test(PKG), "-y")
        assert executable().is_file()


class TestVerify:
    @pytest.mark.verify
    def test_embedded_web_api_and_download(self, tmp_path):
        # Upstream defaults to a public bind and storage beside its executable.
        # Explicit disposable paths and a kernel-selected loopback port keep the
        # smoke independent of user configuration, other tests and the payload.
        env = {k: v for k, v in os.environ.items() if not k.startswith("GOPEED_")}
        env.update(HOME=str(tmp_path), USERPROFILE=str(tmp_path),
                   XDG_CONFIG_HOME=str(tmp_path / "config-home"),
                   XDG_CACHE_HOME=str(tmp_path / "cache"))
        downloads = tmp_path / "downloads"
        downloads.mkdir()
        config = tmp_path / "config.json"
        config.write_text(json.dumps({"downloadConfig": {
            "downloadDir": str(downloads),
            "protocolConfig": {"bt": {"autoUpdateTrackers": False,
                                      "disableDht": True, "disablePex": True,
                                      "trackerSubscribeUrls": []}},
        }}), encoding="utf-8")
        opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
        # Exercise the routed command, then run the payload directly: terminating
        # a Windows xlings shim does not guarantee termination of its child.
        help_result = subprocess.run([str(executable()), "--help"], cwd=tmp_path,
                                     env=env, text=True, capture_output=True,
                                     check=True, timeout=10)
        assert "Storage directory" in help_result.stdout + help_result.stderr
        namespace = under_test(PKG).split(":", 1)[0]
        suffix = ".exe" if os.name == "nt" else ""
        payloads = list((Path(xlings_home()) / "data" / "xpkgs" /
                         (namespace + "-x-" + PKG)).glob("*/gopeed" + suffix))
        assert len(payloads) == 1, payloads
        log_path = tmp_path / "server.log"
        with log_path.open("w", encoding="utf-8") as log:
            proc = subprocess.Popen([
                str(payloads[0]), "--address", "127.0.0.1", "--port", "0",
                "--storage-dir", str(tmp_path / "state"),
                "--temp-dir", str(tmp_path / "temp"), "--config", str(config),
            ], cwd=tmp_path, env=env, stdout=log, stderr=subprocess.STDOUT)
            try:
                deadline = time.monotonic() + 15
                while True:
                    text = log_path.read_text(encoding="utf-8", errors="replace")
                    match = re.search(r"Server start success on (http://127\.0\.0\.1:\d+)", text)
                    if match:
                        base = match[1]
                        break
                    assert proc.poll() is None, text
                    assert time.monotonic() < deadline, text
                    time.sleep(0.05)

                def api(path, payload=None):
                    data = None if payload is None else json.dumps(payload).encode()
                    req = urllib.request.Request(base + "/api/v1/" + path, data=data,
                                                 headers={"Content-Type": "application/json"})
                    with opener.open(req, timeout=5) as response:
                        result = json.load(response)
                    assert result["code"] == 0, result
                    return result["data"]

                info = api("info")
                assert re.fullmatch(r"\d+\.\d+\.\d+.*", info["version"]), info
                assert info["os"] == {"Linux": "linux", "Darwin": "darwin",
                                      "Windows": "windows"}[platform.system()]
                assert api("tasks") == []
                for path, marker in [("/", b"flutter_bootstrap.js"),
                                     ("/flutter_bootstrap.js", b"_flutter"),
                                     ("/main.dart.js", b"dartProgram")]:
                    with opener.open(base + path, timeout=5) as response:
                        assert marker in response.read(), path

                # A real HTTP source, not a mocked Gopeed endpoint. No internet
                # or third-party server is needed to verify the download engine.
                source = tmp_path / "source"
                source.mkdir()
                content = b"Gopeed isolated download test\n" * 64
                (source / "fixture.txt").write_bytes(content)
                handler = functools.partial(http.server.SimpleHTTPRequestHandler,
                                            directory=str(source))
                server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), handler)
                thread = threading.Thread(target=server.serve_forever, daemon=True)
                thread.start()
                try:
                    task_id = api("tasks", {
                        "req": {"url": f"http://127.0.0.1:{server.server_port}/fixture.txt",
                                "proxy": {"mode": "none"}},
                        "opts": {"path": str(downloads), "name": "result.txt",
                                 "skipAutoCategorize": True},
                    })
                    assert isinstance(task_id, str) and task_id
                    target = downloads / "result.txt"
                    deadline = time.monotonic() + 15
                    while not target.is_file() or target.read_bytes() != content:
                        assert time.monotonic() < deadline, api("tasks/" + task_id)
                        time.sleep(0.05)
                    assert api("tasks/" + task_id)["id"] == task_id
                finally:
                    server.shutdown()
                    server.server_close()
                    thread.join(timeout=5)
            finally:
                if proc.poll() is None:
                    proc.terminate()
                try:
                    proc.wait(timeout=10)
                except subprocess.TimeoutExpired:
                    proc.kill()
                    proc.wait(timeout=5)
                assert proc.poll() is not None
