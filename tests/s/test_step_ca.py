"""step-ca: isolated installation and an offline, TLS-verified ACME server."""
import hashlib
import json
import os
from pathlib import Path
import socket
import ssl
import subprocess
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
    assert_valid_xvm_node_kinds,
    assert_xim_add_succeeds,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "step-ca"
PKG_FILE = "pkgs/s/step-ca.lua"

# Public test-only CA/key, valid 2020-2120. Never use this key outside tests.
# Embedding the fixture avoids a runtime dependency on openssl or the step CLI.
ROOT_CERT = """-----BEGIN CERTIFICATE-----
MIIBejCCAR+gAwIBAgIBATAKBggqhkjOPQQDAjAjMSEwHwYDVQQDDBh4bGluZ3Mg
c3RlcC1jYSB0ZXN0IHJvb3QwIBcNMjAwMTAxMDAwMDAwWhgPMjEyMDAxMDEwMDAw
MDBaMCMxITAfBgNVBAMMGHhsaW5ncyBzdGVwLWNhIHRlc3Qgcm9vdDBZMBMGByqG
SM49AgEGCCqGSM49AwEHA0IABAa7e2MhDoWxlurDF7MCVSingR7HnkOgg/YmZnec
Uf4SMUZxu9XAT9AHdHHWud2AG/A2JbeppCRRuvIbbwBpME+jQjBAMA8GA1UdEwEB
/wQFMAMBAf8wDgYDVR0PAQH/BAQDAgGGMB0GA1UdDgQWBBRdlR9v4vtLr7x1SaFv
56mDsQQTFDAKBggqhkjOPQQDAgNJADBGAiEA2QDn4SZ+zVYz7+zJf1uBlikKFrGi
J+XBvbOLle16UPICIQCH6+RJI2Enu24C9UdvH9oBqbFgsYz4n0yubzAMQDu7Tg==
-----END CERTIFICATE-----
"""
ROOT_KEY = """-----BEGIN PRIVATE KEY-----
MIGHAgEAMBMGByqGSM49AgEGCCqGSM49AwEHBG0wawIBAQQgr/NLr/l6hox6aZUn
8JZqr8aWn6KhjK+YwvUzB79A4DChRANCAAQGu3tjIQ6FsZbqwxezAlUop4Eex55D
oIP2JmZ3nFH+EjFGcbvVwE/QB3Rx1rndgBvwNiW3qaQkUbryG28AaTBP
-----END PRIVATE KEY-----
"""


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

    @pytest.mark.static
    def test_registration(self, meta):
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)


class TestIsolation:
    @pytest.mark.isolation
    def test_hooks(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)


class TestIndex:
    @pytest.mark.index
    def test_add(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test(PKG), timeout=120)


class TestVerify:
    @pytest.mark.verify
    def test_offline_ca_and_acme(self, tmp_path):
        suffix = ".exe" if os.name == "nt" else ""
        subos = os.environ.get("XLINGS_TEST_SUBOS", "current")
        shim = Path(xlings_home()) / "subos" / subos / "bin" / (PKG + suffix)
        assert shim.is_file(), f"Missing isolated shim: {shim}"
        cert = tmp_path / "root.pem"
        key = tmp_path / "root.key"
        cert.write_text(ROOT_CERT, encoding="ascii")
        key.write_text(ROOT_KEY, encoding="ascii")
        key.chmod(0o600)
        # Reserve a host-assigned port; never listen on a public interface.
        with socket.socket() as reservation:
            reservation.bind(("127.0.0.1", 0))
            port = reservation.getsockname()[1]
        base = f"https://127.0.0.1:{port}"
        config = tmp_path / "ca.json"
        config.write_text(json.dumps({
            "root": str(cert), "crt": str(cert), "key": str(key),
            "address": f"127.0.0.1:{port}", "dnsNames": ["127.0.0.1"],
            "logger": {"format": "json"},
            "db": {"type": "badgerv2", "dataSource": str(tmp_path / "db")},
            "authority": {"provisioners": [{"type": "ACME", "name": "local"}]},
        }), encoding="utf-8")
        env = {k: v for k, v in os.environ.items() if not k.startswith("STEP")}
        for name in ("HOME", "USERPROFILE", "APPDATA", "LOCALAPPDATA", "XDG_CONFIG_HOME", "XDG_DATA_HOME", "XDG_CACHE_HOME", "STEPPATH"):
            directory = tmp_path / name.lower()
            directory.mkdir()
            env[name] = str(directory)
        opener = urllib.request.build_opener(
            urllib.request.ProxyHandler({}),
            urllib.request.HTTPSHandler(context=ssl.create_default_context(cafile=str(cert))),
        )
        log = tmp_path / "server.log"
        with log.open("wb") as output:
            process = subprocess.Popen([str(shim), str(config)], cwd=tmp_path, env=env,
                                       stdout=output, stderr=subprocess.STDOUT)
            try:
                deadline = time.monotonic() + 15
                while True:
                    assert process.poll() is None, log.read_text(errors="replace")
                    try:
                        with opener.open(base + "/health", timeout=1) as response:
                            health = json.load(response)
                        break
                    except (urllib.error.URLError, TimeoutError):
                        assert time.monotonic() < deadline, log.read_text(errors="replace")
                        time.sleep(0.1)
                assert health == {"status": "ok"}
                # The root endpoint must serve the configured CA, not an unrelated certificate.
                fingerprint = hashlib.sha256(ssl.PEM_cert_to_DER_cert(ROOT_CERT)).hexdigest()
                with opener.open(base + "/root/" + fingerprint, timeout=5) as response:
                    served_root = json.load(response)["ca"]
                assert ssl.PEM_cert_to_DER_cert(served_root) == ssl.PEM_cert_to_DER_cert(ROOT_CERT)
                with opener.open(base + "/acme/local/directory", timeout=5) as response:
                    directory = json.load(response)
                assert directory["newAccount"] == base + "/acme/local/new-account"
                assert directory["newOrder"] == base + "/acme/local/new-order"
                request = urllib.request.Request(directory["newNonce"], method="HEAD")
                with opener.open(request, timeout=5) as response:
                    assert response.status == 200
                    assert response.headers["Replay-Nonce"]
            finally:
                process.terminate()
                try:
                    process.wait(timeout=5)
                except subprocess.TimeoutExpired:
                    process.kill()
                    process.wait(timeout=5)
