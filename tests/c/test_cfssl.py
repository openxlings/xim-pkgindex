"""Official standalone CFSSL command; no system CA or service configuration."""
import json
import os
from pathlib import Path
import platform
import re
import shutil
import subprocess
import sys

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

PKG = "cfssl"
PKG_FILE = "pkgs/c/cfssl.lua"
ROOT = Path(__file__).resolve().parents[2]
SUPPORTED = pytest.mark.skipif(
    (sys.platform, platform.machine().lower()) not in {
        ("linux", "x86_64"), ("linux", "aarch64"), ("linux", "arm64"),
        ("darwin", "x86_64"), ("darwin", "arm64"), ("darwin", "aarch64"),
        ("win32", "amd64"), ("win32", "x86_64"),
    },
    reason="No indexed upstream binary for this platform/architecture",
)


def _shim():
    suffix = ".exe" if os.name == "nt" else ""
    names = [os.environ["XLINGS_TEST_SUBOS"]] if os.environ.get("XLINGS_TEST_SUBOS") else ["current", "default"]
    for name in names:
        candidate = Path(xlings_home()) / "subos" / name / "bin" / (PKG + suffix)
        if candidate.is_file():
            return candidate
    pytest.fail("Installed cfssl shim is missing")


class TestStatic:
    @pytest.mark.static
    def test_metadata(self):
        meta = parse_xpkg(PKG_FILE)
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_no_typos(PKG_FILE)
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)
        assert meta.spec == "2" and meta.name == PKG

    @pytest.mark.static
    def test_resource_and_update_matrix(self):
        lua = shutil.which("lua5.4") or shutil.which("lua")
        if not lua:
            pytest.skip("Lua interpreter is unavailable")
        result = subprocess.run(
            [lua, "-", str(ROOT / PKG_FILE)], cwd=ROOT, text=True,
            capture_output=True, timeout=15, input=r'''
function import() end
dofile(arg[1])
assert(#package.programs == 1 and package.programs[1] == "cfssl")
local auto = package.extensions.autoupdate
local expected = { linux = {"x86_64", "aarch64"}, macosx = {"x86_64", "aarch64"}, windows = {"x86_64"} }
assert(auto.resources.GLOBAL.required and not auto.resources.CN)
for plat, arches in pairs(expected) do
    local p = assert(package.xpm[plat])
    local version = assert(p.latest.ref)
    local release = assert(p[version])
    local seen = 0
    for _ in pairs(release.sha256) do seen = seen + 1 end
    assert(seen == #arches)
    for _, arch in ipairs(arches) do
        local hash = assert(release.sha256[arch])
        assert(#hash == 64 and hash:match("^[a-f0-9]+$"))
        local alias = release.arch_alias and release.arch_alias[arch] or arch
        local url = p.source:gsub("%${version}", version):gsub("%${arch_alias}", alias)
        local update = assert(auto.resources.GLOBAL.url[plat][arch]):gsub("%${version}", version)
        assert(url == update, "updater and installer must select the same asset")
    end
end
assert(not auto.resources.GLOBAL.url.windows.aarch64)
''',
        )
        assert result.returncode == 0, result.stdout + result.stderr


class TestIsolation:
    @pytest.mark.isolation
    def test_subos_only(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        source = (ROOT / PKG_FILE).read_text(encoding="utf-8")
        assert set(re.findall(r'import\("([^"]+)"\)', source)) <= {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo",
            "xim.libxpkg.system", "xim.libxpkg.xvm",
        }
        assert not re.search(r'\b(?:path\.|is_host\(|os\.host\(|raise\()', source)


class TestIndex:
    @pytest.mark.index
    def test_registration(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    @SUPPORTED
    def test_install(self):
        assert_install_succeeds(under_test(PKG))


class TestVerify:
    @pytest.mark.verify
    @SUPPORTED
    def test_version_and_help(self):
        result = subprocess.run(
            [str(_shim()), "version"], capture_output=True, text=True, timeout=15,
        )
        assert result.returncode == 0, result.stdout + result.stderr
        assert "Version: 1.7.2" in result.stdout
        help_result = subprocess.run(
            [str(_shim()), "genkey", "-help"], capture_output=True, text=True, timeout=15,
        )
        assert help_result.returncode == 0, help_result.stdout + help_result.stderr
        assert "genkey" in help_result.stdout + help_result.stderr

    @pytest.mark.verify
    @SUPPORTED
    def test_generate_csr_without_ca(self, tmp_path):
        request = tmp_path / "request.json"
        request.write_text(json.dumps({
            "CN": "cfssl-test.localhost",
            "hosts": ["localhost", "127.0.0.1"],
            "key": {"algo": "ecdsa", "size": 256},
        }), encoding="utf-8")
        result = subprocess.run(
            [str(_shim()), "genkey", str(request)], cwd=tmp_path,
            capture_output=True, text=True, timeout=30,
        )
        assert result.returncode == 0, result.stderr
        generated = json.loads(result.stdout)
        assert generated["csr"].startswith("-----BEGIN CERTIFICATE REQUEST-----")
        assert generated["key"].startswith("-----BEGIN EC PRIVATE KEY-----")
        assert "cert" not in generated  # No CA or certificate is created.
        assert set(tmp_path.iterdir()) == {request}
