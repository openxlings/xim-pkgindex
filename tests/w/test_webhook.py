"""Official webhook archives and a bounded localhost command-execution smoke."""
import json
import os
from pathlib import Path
import re
import socket
import subprocess
import sys
import time
import urllib.error
import urllib.request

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
    assert_uses_new_api,
    assert_valid_spec,
    assert_valid_type,
    assert_xim_add_succeeds,
    assert_xvm_registered,
)
from tests.lib.platform_utils import current_arch, current_platform, under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "webhook"
PKG_FILE = "pkgs/w/webhook.lua"
SUPPORTED = pytest.mark.skipif(
    not (current_platform() == "linux" and current_arch() in {"x86_64", "arm64", "aarch64"}
         or current_platform() == "macosx" and current_arch() == "x86_64"),
    reason="upstream archives support Linux x86_64/ARM64 and macOS Intel only",
)


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


@pytest.fixture(scope="module")
def shim():
    root = Path(xlings_home()) / "subos"
    selected = os.environ.get("XLINGS_TEST_SUBOS")
    candidates = [root / selected] if selected else [root / "current", root / "default"]
    for subos in candidates:
        executable = subos / "bin" / PKG
        if executable.is_file():
            return executable
    pytest.fail("webhook shim missing from the selected isolated subos")


class TestStatic:
    @pytest.mark.static
    def test_metadata(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_no_typos(PKG_FILE)
        assert meta.spec == "2"
        assert meta.programs == [PKG]
        assert set(meta.platforms) == {"linux", "macosx"}
        assert_config_registers_package_name(meta)

    @pytest.mark.static
    def test_verified_resources(self, meta):
        src = meta.raw_content
        xpm = src.split("    xpm = {", 1)[1].split('\nimport(', 1)[0]
        linux, macosx = xpm.split("        macosx = {", 1)
        assert re.findall(r'\["latest"\] = \{ ref = "([^"]+)" \}', xpm) == ["2.8.3", "2.8.3"]
        assert 'x86_64 = "3cdf93f0615f11bfc575c158d0d613666394228f6e830ff6f792178933773f7b"' in linux
        assert 'aarch64 = "960187f361ca49403e0d3fce546c0a1999095a4ee6934a57ab8fef3170f2ddc8"' in linux
        assert 'x86_64 = "28d061d35b34923ebab2fd8c7d7096bcecb5788e25b1c55a7bb318a5c1436e89"' in macosx
        assert "aarch64" not in macosx
        assert "webhook-linux-${arch_alias}.tar.gz" in linux
        assert "webhook-darwin-${arch_alias}.tar.gz" in macosx
        assert 'arch_alias = { x86_64 = "amd64", aarch64 = "arm64" }' in linux
        assert 'arch_alias = { x86_64 = "amd64" }' in macosx
        assert "deps =" not in src  # both upstream Linux ELFs are static

    @pytest.mark.static
    def test_updater_covers_full_matrix(self, meta):
        declaration = meta.raw_content.split("    xpm = {", 1)[0]
        assert 'source = "https://github.com/adnanh/webhook/releases"' in declaration
        assert re.findall(r'https://github.com/adnanh/webhook/releases/download/\$\{tag\}/([^"\n]+)', declaration) == [
            "webhook-linux-amd64.tar.gz", "webhook-linux-arm64.tar.gz", "webhook-darwin-amd64.tar.gz",
        ]
        assert "CN =" not in declaration
        assert "update = true" not in declaration


class TestIndex:
    @pytest.mark.index
    def test_register(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestIsolation:
    @pytest.mark.isolation
    def test_isolation(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)

    @pytest.mark.isolation
    def test_hooks_only_land_payload_and_register(self, meta):
        assert set(meta.imports) == {
            "xim.libxpkg.pkginfo", "xim.libxpkg.xvm", "xim.pkgindex.payload",
        }
        hooks = meta.raw_content.split('\nimport(', 1)[1]
        assert 'payload.present{"webhook"}' in hooks
        assert 'payload.require{"webhook"}' in hooks
        assert 'xvm.add("webhook", { bindir = pkginfo.install_dir() })' in hooks
        assert 'xvm.remove("webhook")' in hooks
        for forbidden in ("os.exec", "system.exec", "os.setenv", "os.addenv", "io.open", "path.", "os.host", "raise("):
            assert forbidden not in hooks


class TestLifecycle:
    @pytest.mark.lifecycle
    @SUPPORTED
    def test_install(self):
        assert_install_succeeds(under_test(PKG), timeout=120)


class TestVerify:
    @pytest.mark.verify
    @SUPPORTED
    def test_version(self, shim):
        result = subprocess.run([str(shim), "-version"], capture_output=True, text=True, timeout=5)
        assert result.returncode == 0, result.stderr
        expected = os.environ.get("XLINGS_TEST_VERSION", "2.8.3")
        assert f"webhook version {expected}" in result.stdout

    @pytest.mark.verify
    @SUPPORTED
    def test_registration(self, monkeypatch):
        if not os.environ.get("XLINGS_TEST_SUBOS"):
            selected = "current" if (Path(xlings_home()) / "subos/current").is_dir() else "default"
            monkeypatch.setenv("XLINGS_TEST_SUBOS", selected)
        assert_xvm_registered(PKG)

    @pytest.mark.verify
    @SUPPORTED
    def test_local_hook_executes_command(self, shim, tmp_path):
        # Bind only loopback; no hook files, daemon or service are installed by the recipe.
        with socket.socket() as probe:
            probe.bind(("127.0.0.1", 0))
            port = probe.getsockname()[1]
        hooks = tmp_path / "hooks.json"
        hooks.write_text(json.dumps([{
            "id": "xpkg-smoke",
            "execute-command": sys.executable,
            "command-working-directory": str(tmp_path),
            "include-command-output-in-response": True,
            "pass-arguments-to-command": [
                {"source": "string", "name": "-c"},
                {"source": "string", "name": "print('xpkg-webhook-ok')"},
            ],
            "http-methods": ["POST"],
        }]), encoding="utf-8")
        env = dict(os.environ, HOME=str(tmp_path), XDG_CONFIG_HOME=str(tmp_path / "config"),
                   XDG_CACHE_HOME=str(tmp_path / "cache"))
        # Ignore ambient HTTP proxies for this strictly local request.
        opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
        with (tmp_path / "webhook.log").open("w+") as log:
            proc = subprocess.Popen(
                [str(shim), "-ip", "127.0.0.1", "-port", str(port), "-hooks", str(hooks), "-verbose"],
                cwd=tmp_path, env=env, stdout=log, stderr=subprocess.STDOUT,
            )
            try:
                deadline = time.monotonic() + 8
                while True:
                    if proc.poll() is not None:
                        log.seek(0)
                        pytest.fail(f"webhook exited before serving: {log.read()}")
                    try:
                        request = urllib.request.Request(
                            f"http://127.0.0.1:{port}/hooks/xpkg-smoke", data=b"{}",
                            headers={"Content-Type": "application/json"}, method="POST",
                        )
                        with opener.open(request, timeout=2) as response:
                            assert response.status == 200
                            assert response.read().decode().strip() == "xpkg-webhook-ok"
                        break
                    except urllib.error.URLError:
                        if time.monotonic() >= deadline:
                            log.seek(0)
                            pytest.fail(f"webhook did not serve localhost: {log.read()}")
                        time.sleep(0.05)
            finally:
                proc.terminate()
                try:
                    proc.wait(timeout=3)
                except subprocess.TimeoutExpired:
                    proc.kill()
                    proc.wait(timeout=3)
