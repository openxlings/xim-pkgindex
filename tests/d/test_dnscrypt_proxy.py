"""DNSCrypt proxy: isolated CLI payload, never a system DNS/service installer."""
import os
from pathlib import Path
import re
import shutil
import subprocess

import pytest

from tests.lib.assertions import (
    assert_config_registers_package_name,
    assert_no_bashrc_modification,
    assert_no_direct_path_modification,
    assert_no_direct_pkg_manager,
    assert_no_exec_xvm,
    assert_no_typos,
    assert_platform_supported,
    assert_required_fields,
    assert_uses_new_api,
    assert_valid_spec,
    assert_valid_type,
    assert_valid_xvm_node_kinds,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "dnscrypt-proxy"
PKG_FILE = "pkgs/d/dnscrypt-proxy.lua"
VERSION = "2.1.21"
REPO = Path(__file__).resolve().parents[2]
SAMPLES = (
    "LICENSE", "example-dnscrypt-proxy.toml", "localhost.pem",
    "example-allowed-ips.txt", "example-allowed-names.txt",
    "example-blocked-ips.txt", "example-blocked-names.txt",
    "example-captive-portals.txt", "example-cloaking-rules.txt",
    "example-forwarding-rules.txt",
)


def _xlings(*args):
    exe = shutil.which("xlings")
    assert exe, "xlings is required"
    result = subprocess.run(
        [exe, *args, "--agent"], cwd=REPO, capture_output=True,
        text=True, encoding="utf-8", timeout=180,
    )
    output = result.stdout + result.stderr
    assert result.returncode == 0, output
    assert "[error]" not in output.lower(), output
    return output


def _payload():
    namespace = under_test(PKG).split(":", 1)[0]
    version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
    return Path(xlings_home()) / "data" / "xpkgs" / f"{namespace}-x-{PKG}" / version


def _shim():
    suffix = ".exe" if os.name == "nt" else ""
    base = Path(xlings_home()) / "subos"
    for subos in (os.environ.get("XLINGS_TEST_SUBOS", "current"), "default"):
        candidate = base / subos / "bin" / (PKG + suffix)
        if candidate.is_file():
            return candidate
    pytest.fail(f"Missing isolated {PKG} shim under {base}")


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_metadata(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert meta.spec == "2"
        assert_valid_type(meta)
        assert_no_typos(PKG_FILE)
        assert_valid_xvm_node_kinds(meta)
        assert_config_registers_package_name(meta)
        for platform in ("linux", "macosx", "windows"):
            assert_platform_supported(meta, platform)
        assert meta.programs == [PKG]
        assert meta.has_installed and meta.has_install and meta.has_uninstall

    @pytest.mark.static
    def test_verified_resources(self):
        lua = shutil.which("lua5.4") or shutil.which("lua")
        assert lua, "Lua 5.2+ is required to evaluate the resource matrix"
        script = r'''
import = function() end
assert(loadfile(arg[1]))()
local expected = {
    linux = {
        x86_64 = { "linux_x86_64", "tar.gz", "22561e748066de5a4a6fc383d7a6bb0826c895b50afe34077a5784eee5e238c0" },
        aarch64 = { "linux_arm64", "tar.gz", "233f5a2ca420af0721ae103f25d6d6b5b7eb2349c043d4396f8579002661c976" },
    },
    macosx = {
        x86_64 = { "macos_x86_64", "zip", "6a7a9d9d32c2e9410d6d9289ea596f54cb536695de3099bf2bd5b2a6e8dca581" },
        aarch64 = { "macos_arm64", "zip", "7a629803a0eb992003edcfa37f164ddd91c9503115d8555d6a2025eecc8dadf0" },
    },
    windows = {
        x86_64 = { "win64", "zip", "d4eaf32b53ed47351d7d4a92675fecd578f1a47f4fcdda0b31464ee6132ee033" },
        aarch64 = { "winarm", "zip", "bd646eed71a57e8334a4339d792fe4c52e1a947e1934071318976d35ed350820" },
    },
}
assert(#package.archs == 2)
assert(package.archs[1] == "x86_64" and package.archs[2] == "aarch64")
for platform, arches in pairs(expected) do
    local matrix = assert(package.xpm[platform])
    assert(matrix.latest.ref == "2.1.21")
    local count = 0
    for arch, resource in pairs(matrix["2.1.21"]) do
        local e = assert(arches[arch])
        local url = "https://github.com/DNSCrypt/dnscrypt-proxy/releases/download/2.1.21/dnscrypt-proxy-" .. e[1] .. "-2.1.21." .. e[2]
        assert(resource.url == url)
        assert(resource.sha256 == e[3])
        count = count + 1
    end
    assert(count == 2)
end
'''
        result = subprocess.run(
            [lua, "-", PKG_FILE], input=script, cwd=REPO,
            capture_output=True, text=True, timeout=10,
        )
        assert result.returncode == 0, result.stdout + result.stderr


class TestIsolation:
    @pytest.mark.isolation
    @pytest.mark.parametrize("check", [
        assert_no_exec_xvm, assert_no_bashrc_modification,
        assert_no_direct_path_modification, assert_uses_new_api,
        assert_no_direct_pkg_manager,
    ])
    def test_standard_policies(self, check):
        check(PKG_FILE)

    @pytest.mark.isolation
    def test_portable_api_and_no_service_actions(self):
        source = (REPO / PKG_FILE).read_text(encoding="utf-8")
        assert set(re.findall(r'import\("([^"]+)"\)', source)) <= {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.system",
            "xim.libxpkg.xvm", "xim.pkgindex.payload",
        }
        assert not re.search(r'\b(?:path\.|is_host\(|os\.host\(|raise\()', source)
        assert not re.search(r'systemctl|resolv\.conf|sc\.exe|netsh|service-install\.bat|\-service', source)


class TestIndex:
    @pytest.mark.index
    def test_registration(self):
        _xlings("config", "--add-xpkg", str(REPO / PKG_FILE))


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        _xlings("install", under_test(PKG, os.environ.get("XLINGS_TEST_VERSION", VERSION)), "--yes")


class TestVerify:
    @pytest.mark.verify
    def test_payload(self):
        suffix = ".exe" if os.name == "nt" else ""
        for name in (PKG + suffix, *SAMPLES):
            assert (_payload() / name).is_file(), f"Missing payload: {name}"
        license_text = (_payload() / "LICENSE").read_text(encoding="utf-8")
        assert "Permission to use, copy, modify" in license_text
        assert "[sources" in (_payload() / "example-dnscrypt-proxy.toml").read_text(encoding="utf-8")
        assert not (_payload() / "dnscrypt-proxy.toml").exists(), "No active DNS configuration should be created"

    @pytest.mark.verify
    def test_version(self):
        result = subprocess.run([str(_shim()), "-version"], capture_output=True, text=True, timeout=15)
        assert result.returncode == 0, result.stdout + result.stderr
        assert result.stdout.strip() == os.environ.get("XLINGS_TEST_VERSION", VERSION)

    @pytest.mark.verify
    def test_help(self):
        result = subprocess.run([str(_shim()), "-help"], capture_output=True, text=True, timeout=15)
        output = result.stdout + result.stderr
        assert result.returncode == 0, output
        assert "-config" in output and "-check" in output and "-version" in output
        # The stock -check path initializes networking and downloads resolver
        # sources before returning; do not use it as an offline smoke test.
