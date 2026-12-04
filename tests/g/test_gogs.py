"""Gogs package checks: native shim, intact payload and offline certificates."""
import os
from pathlib import Path
import re
import shutil
import ssl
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
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xlings_client import XlingsClient
from tests.lib.xpkg_parser import parse_xpkg
from tests.lib.xvm_client import XvmClient

PKG = "gogs"
PKG_FILE = "pkgs/g/gogs.lua"
VERSION = "0.14.4"
REPO = Path(__file__).resolve().parents[2]


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_metadata(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_valid_xvm_node_kinds(meta)
        assert_config_registers_package_name(meta)
        assert_no_typos(PKG_FILE)
        assert meta.spec == "2"
        assert meta.programs == [PKG]

    @pytest.mark.static
    def test_resources_have_git_dependency_and_update_coverage(self, meta):
        assert set(meta.platforms) == {"linux", "windows"}
        lua = shutil.which("lua5.4") or shutil.which("lua")
        if not lua:
            pytest.skip("Lua interpreter is unavailable")
        result = subprocess.run(
            [lua, "-", str(REPO / PKG_FILE), VERSION],
            input='''
import = function() end
dofile(arg[1])
local version = arg[2]
local auto = assert(package.extensions.autoupdate)
assert(auto.source == package.repo .. "/releases")
assert(auto.resources.GLOBAL.required == true)
assert(auto.resources.CN == nil)
local matrix = {linux = {"x86_64", "aarch64"}, windows = {"x86_64"}}
for platform, arches in pairs(matrix) do
    local section = assert(package.xpm[platform])
    assert(section.latest.ref == version)
    assert(#section.deps.runtime == 1 and section.deps.runtime[1] == "xim:git")
    local entry = assert(section[version])
    local count = 0
    for _ in pairs(entry.sha256) do count = count + 1 end
    assert(count == #arches)
    for _, arch in ipairs(arches) do
        local hash = assert(entry.sha256[arch])
        assert(#hash == 64 and hash:match("^%x+$"))
        local url = section.source:gsub("%${version}", version)
            :gsub("%${arch_alias}", assert(entry.arch_alias[arch]))
        local template = assert(auto.resources.GLOBAL.url[platform][arch])
        assert(template:gsub("%${tag}", "v" .. version) == url)
    end
end
assert(package.xpm.macosx == nil)
assert(auto.resources.GLOBAL.url.windows.aarch64 == nil)
''',
            text=True, capture_output=True, timeout=15,
        )
        assert result.returncode == 0, result.stdout + result.stderr


class TestIsolation:
    @pytest.mark.isolation
    def test_hook_api_and_environment(self, meta):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        assert set(meta.imports) <= {
            "xim.libxpkg.pkginfo", "xim.libxpkg.xvm",
            "xim.pkgindex.payload", "xim.pkgindex.shell",
        }
        assert not re.search(
            r'\b(?:path\.|is_host\(|os\.host\(|os\.curdir\(|os\.execv\(|raise\()',
            meta.raw_content,
        )


class TestIndex:
    @pytest.mark.index
    def test_register(self):
        success, output = XlingsClient.xim_add_xpkg(str(REPO / PKG_FILE))
        assert success, output


@pytest.fixture(scope="module")
def installed_program():
    # CI's preceding install/uninstall job leaves no package behind. Both the
    # lifecycle and verify selections therefore install their own prerequisite.
    success, output = XlingsClient.install(under_test(PKG), timeout=300)
    assert success and "[error]" not in output.lower(), output
    suffix = ".exe" if os.name == "nt" else ""
    subos = os.environ.get("XLINGS_TEST_SUBOS", "current")
    program = Path(xlings_home()) / "subos" / subos / "bin" / (PKG + suffix)
    try:
        assert program.is_file(), f"Missing isolated shim: {program}"
        yield program
    finally:
        success, output = XlingsClient.remove(under_test(PKG))
        assert success and "[error]" not in output.lower(), output
        assert not program.exists(), f"Shim survived uninstall: {program}"
        assert XvmClient.info(PKG) is None


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_complete_payload_and_registration(self, installed_program):
        assert XvmClient.info(PKG) is not None
        assert XvmClient.info("git") is not None, "Declared Git dependency is not routed"
        version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        namespace = under_test(PKG).split(":", 1)[0]
        root = Path(xlings_home()) / "data" / "xpkgs" / f"{namespace}-x-{PKG}" / version
        for relative in (
            "LICENSE", "README.md", "README_ZH.md", "scripts/mysql.sql",
            "scripts/systemd/gogs.service", "scripts/windows/install-as-service.bat",
        ):
            assert (root / relative).is_file(), f"Missing upstream support file: {relative}"
        assert not (root / "custom").exists(), "Installation created user configuration"
        assert not (root / "data").exists(), "Installation initialized server data"


class TestVerify:
    @pytest.mark.verify
    def test_version(self, installed_program, tmp_path):
        result = subprocess.run(
            [str(installed_program), "--version"], cwd=tmp_path,
            capture_output=True, text=True, timeout=15,
        )
        assert result.returncode == 0, result.stdout + result.stderr
        version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        assert f"Gogs version {version}" in result.stdout + result.stderr
        assert not list(tmp_path.iterdir())

    @pytest.mark.verify
    def test_offline_certificate_generation(self, installed_program, tmp_path):
        # This subcommand neither initializes a database nor binds a socket.
        result = subprocess.run(
            [str(installed_program), "cert", "--host", "gogs.invalid,127.0.0.1",
             "--ecdsa-curve", "P256"],
            cwd=tmp_path, capture_output=True, text=True, timeout=20,
        )
        assert result.returncode == 0, result.stdout + result.stderr
        assert {p.name for p in tmp_path.iterdir()} == {"cert.pem", "key.pem"}
        cert = ssl.PEM_cert_to_DER_cert((tmp_path / "cert.pem").read_text())
        assert b"gogs.invalid" in cert
        assert "BEGIN EC PRIVATE KEY" in (tmp_path / "key.pem").read_text()
        if os.name != "nt":
            assert (tmp_path / "key.pem").stat().st_mode & 0o077 == 0
