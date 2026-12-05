"""OAuth2 Proxy package contract and offline CLI configuration validation."""
import json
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
    assert_required_fields,
    assert_uses_new_api,
    assert_valid_spec,
    assert_valid_type,
    assert_valid_xvm_node_kinds,
)
from tests.lib.platform_utils import under_test, xlings_home, xpkgs_dir
from tests.lib.xpkg_parser import parse_xpkg

PKG = "oauth2-proxy"
PKG_FILE = "pkgs/o/oauth2-proxy.lua"
VERSION = "7.15.6"
REPO = Path(__file__).resolve().parents[2]


def _xlings(*args):
    suffix = ".exe" if os.name == "nt" else ""
    binary = Path(xlings_home()) / "bin" / ("xlings" + suffix)
    command = str(binary) if binary.is_file() else shutil.which("xlings")
    assert command, "xlings is required for index and lifecycle tests"
    result = subprocess.run(
        [command, *args, "--agent"], capture_output=True, text=True,
        encoding="utf-8", errors="replace", timeout=180,
    )
    output = result.stdout + result.stderr
    assert result.returncode == 0 and "[error]" not in output.lower(), output
    return output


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
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)

    @pytest.mark.static
    def test_platform_resources(self, meta):
        assert set(meta.platforms) == {"linux", "macosx", "windows"}
        lua = shutil.which("lua5.4") or shutil.which("lua")
        if not lua:
            pytest.skip("Lua interpreter is unavailable")
        subprocess.run(
            [lua, "-", PKG_FILE, VERSION],
            input='''
import = function() end
dofile(arg[1])
local version = arg[2]
local auto = package.extensions.autoupdate
assert(auto.source == package.repo .. "/releases")
assert(auto.resources.GLOBAL.required and not auto.resources.CN)
local matrix = {
    linux = { "x86_64", "aarch64" },
    macosx = { "x86_64", "aarch64" },
    windows = { "x86_64" },
}
for platform, archs in pairs(matrix) do
    local p = assert(package.xpm[platform])
    assert(p.latest.ref == version)
    local v = assert(p[version])
    local count = 0
    for _ in pairs(v.sha256) do count = count + 1 end
    assert(count == #archs)
    for _, arch in ipairs(archs) do
        local hash = assert(v.sha256[arch])
        assert(#hash == 64 and hash:match("^%x+$"))
        local runtime = p.source:gsub("%${version}", version)
            :gsub("%${arch_alias}", v.arch_alias[arch])
        local update = auto.resources.GLOBAL.url[platform][arch]
            :gsub("%${tag}", "v" .. version)
        assert(runtime == update, platform .. "/" .. arch)
    end
end
assert(package.xpm.windows[version].sha256.aarch64 == nil)
''',
            cwd=REPO, text=True, capture_output=True, check=True, timeout=15,
        )


class TestIsolation:
    @pytest.mark.isolation
    def test_isolated_hooks(self, meta):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        assert set(meta.imports) <= {
            "xim.libxpkg.pkginfo", "xim.libxpkg.xvm", "xim.pkgindex.payload",
        }
        assert not re.search(
            r'\b(?:path\.|is_host\(|os\.(?:host|arch|curdir|execv)\(|raise\()',
            meta.raw_content,
        )


class TestIndex:
    @pytest.mark.index
    def test_register_and_search(self):
        _xlings("config", "--add-xpkg", str(REPO / PKG_FILE))
        assert PKG in _xlings("search", PKG)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert "installed" in _xlings("install", under_test(PKG), "--yes").lower()


class TestVerify:
    def _run(self, *args):
        subos = Path(xlings_home()) / "subos"
        bindir = subos / os.environ.get("XLINGS_TEST_SUBOS", "current") / "bin"
        if not bindir.is_dir():
            bindir = subos / "default" / "bin"
        shim = bindir / (PKG + (".exe" if os.name == "nt" else ""))
        assert shim.is_file(), f"Missing oauth2-proxy shim: {shim}"
        # Ignore identity-provider settings inherited by the test runner.
        env = {k: v for k, v in os.environ.items() if not k.startswith("OAUTH2_PROXY_")}
        return subprocess.run(
            [str(shim), *args], capture_output=True, text=True,
            encoding="utf-8", errors="replace", env=env, timeout=20,
        )

    @pytest.mark.verify
    def test_version(self):
        result = self._run("--version")
        assert result.returncode == 0, result.stderr
        assert os.environ.get("XLINGS_TEST_VERSION", VERSION) in result.stdout

    @pytest.mark.verify
    def test_payload_and_registration(self):
        version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        exe = PKG + (".exe" if os.name == "nt" else "")
        roots = list(Path(xpkgs_dir()).glob(f"*-x-{PKG}/{version}"))
        assert any((root / exe).is_file() for root in roots), roots
        subos = Path(xlings_home()) / "subos"
        registry = subos / os.environ.get("XLINGS_TEST_SUBOS", "current") / ".xlings.json"
        if not registry.is_file():
            registry = subos / "default" / ".xlings.json"
        node = json.loads(registry.read_text(encoding="utf-8"))["workspace"][PKG]
        assert node["active"] in node["installed"]
        assert node["active"].split(":")[-1] == version

    @pytest.mark.verify
    def test_offline_configuration(self):
        result = self._run(
            "--config-test", "--provider=github", "--client-id=offline-test",
            "--client-secret=offline-test", "--email-domain=example.invalid",
            "--cookie-secret=0123456789abcdef0123456789abcdef",
            "--upstream=http://127.0.0.1:9/",
        )
        output = result.stdout + result.stderr
        assert result.returncode == 0, output
        assert "configuration is valid" in output

    @pytest.mark.verify
    def test_invalid_cookie_secret_rejected(self):
        result = self._run(
            "--config-test", "--provider=github", "--client-id=offline-test",
            "--client-secret=offline-test", "--email-domain=example.invalid",
            "--cookie-secret=short", "--upstream=http://127.0.0.1:9/",
        )
        output = result.stdout + result.stderr
        assert result.returncode != 0, output
        assert "cookie_secret" in output and "16, 24, or 32 bytes" in output
