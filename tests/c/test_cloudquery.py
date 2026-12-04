"""Tests for the CloudQuery CLI package."""
import os
from pathlib import Path
import re
import shutil
import subprocess

import pytest

from tests.lib.xpkg_parser import parse_xpkg
from tests.lib.assertions import (
    assert_config_registers_package_name,
    assert_install_succeeds,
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
    assert_xim_add_succeeds,
    assert_xvm_registered,
)
from tests.lib.platform_utils import under_test, xlings_home

PKG = "cloudquery"
PKG_FILE = "pkgs/c/cloudquery.lua"
RELEASE_VERSION = "6.51.1"
REPO_ROOT = Path(__file__).resolve().parents[2]


def _run_lua(script, *args):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter is unavailable")
    return subprocess.run(
        [lua, "-", *args],
        input=script,
        text=True,
        capture_output=True,
        check=True,
        cwd=REPO_ROOT,
    ).stdout


def _cloudquery_bin() -> str:
    suffix = ".exe" if os.name == "nt" else ""
    subos = os.environ.get("XLINGS_TEST_SUBOS")
    candidates = [subos] if subos else ["current", "default"]
    for name in candidates:
        candidate = Path(xlings_home()) / "subos" / name / "bin" / f"cloudquery{suffix}"
        if candidate.is_file():
            return str(candidate)
    found = shutil.which(f"cloudquery{suffix}")
    assert found, "cloudquery binary not found in subos bin or PATH"
    return found


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_required_fields(self, meta):
        assert_required_fields(meta)

    @pytest.mark.static
    def test_valid_spec(self, meta):
        assert_valid_spec(meta)

    @pytest.mark.static
    def test_valid_type(self, meta):
        assert_valid_type(meta)

    @pytest.mark.static
    def test_no_typos(self):
        assert_no_typos(PKG_FILE)

    @pytest.mark.static
    def test_config_registers_package_name(self, meta):
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)

    @pytest.mark.static
    def test_platform_matrix(self, meta):
        assert meta.programs == ["cloudquery"]
        for platform in ("linux", "macosx", "windows"):
            assert_platform_supported(meta, platform)

    @pytest.mark.static
    def test_release_resources_and_update_urls(self):
        _run_lua(r'''
import = function() end
assert(loadfile(arg[1]))()
assert(package.spec == "2")
assert(package.xvm_enable == true)
assert(package.extensions.autoupdate.tag == "cli-v${version}")
local expected = {
    linux = {
        x86_64 = { alias = "amd64", sha = "918d1efb2a9da81f6218a4333a8b63cb222ed6e2e8adc4e87816a5602aa4feb4", file = "cloudquery_linux_amd64" },
        aarch64 = { alias = "arm64", sha = "2931f70b64212a94ed48802c3e527a343af381d7f5b0a176ecb1ea17a2bea165", file = "cloudquery_linux_arm64" },
    },
    macosx = {
        x86_64 = { alias = "amd64", sha = "57592cae02ba434abcfbec63d18d72532345b6b37fe883439a2e75622c4deb56", file = "cloudquery_darwin_amd64" },
        aarch64 = { alias = "arm64", sha = "e645a8488de43af3ab3e13fa49d8a18bbfda165f12a9f621598bbdcf3e152abf", file = "cloudquery_darwin_arm64" },
    },
    windows = {
        x86_64 = { alias = "amd64", sha = "31ccf8808561ba47fc3c9e56b7d39e174fec431b3d1dcc9e86d0590d0c16f479", file = "cloudquery_windows_amd64.exe" },
    },
}
for platform, arches in pairs(expected) do
    local p = assert(package.xpm[platform], "missing platform: " .. platform)
    assert(p.latest.ref and p[p.latest.ref], "latest must reference an available release on " .. platform)
    local version = assert(p["6.51.1"], "missing verified baseline release on " .. platform)
    local autoupdate = package.extensions.autoupdate.resources.GLOBAL.url[platform]
    for arch, info in pairs(arches) do
        assert(version.arch_alias[arch] == info.alias, platform .. "/" .. arch .. " alias")
        assert(version.sha256[arch] == info.sha, platform .. "/" .. arch .. " checksum")
        local install_url = p.source.GLOBAL:gsub("%${version}", "6.51.1"):gsub("%${arch_alias}", info.alias)
        local update_url = autoupdate[arch]:gsub("%${tag}", "cli-v6.51.1")
        local wanted = "https://github.com/cloudquery/cloudquery/releases/download/cli-v6.51.1/" .. info.file
        assert(install_url == wanted, platform .. "/" .. arch .. " install URL: " .. install_url)
        assert(update_url == wanted, platform .. "/" .. arch .. " updater URL: " .. update_url)
    end
    if platform == "windows" then
        assert(version.arch_alias.aarch64 == nil and version.sha256.aarch64 == nil,
               "unexpected Windows arm64 asset")
    end
end
''', PKG_FILE)

    @pytest.mark.static
    def test_missing_download_does_not_replace_existing_install(self, tmp_path):
        installed_dir = tmp_path / "install"
        installed_dir.mkdir()
        executable = installed_dir / "cloudquery"
        executable.write_text("existing payload", encoding="utf-8")
        missing = tmp_path / "missing-binary"
        _run_lua(r'''
import = function() end
pkginfo = { install_file = function() return arg[2] end,
            install_dir = function() return arg[3] end }
os.isfile = function(p)
    local f = io.open(p, "rb")
    if not f then return false end
    f:close()
    return true
end
os.tryrm = function() error("existing install must not be deleted") end
assert(loadfile(arg[1]))()
local ok, err = pcall(install)
assert(not ok, "missing payload was accepted")
assert(tostring(err):find("downloaded executable not found", 1, true), tostring(err))
assert(tostring(err):find(arg[2], 1, true), tostring(err))
''', PKG_FILE, str(missing), str(installed_dir))
        assert executable.read_text(encoding="utf-8") == "existing payload"


class TestIndex:
    @pytest.mark.index
    def test_xim_add(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestIsolation:
    @pytest.mark.isolation
    def test_no_exec_xvm(self):
        assert_no_exec_xvm(PKG_FILE)

    @pytest.mark.isolation
    def test_no_bashrc(self):
        assert_no_bashrc_modification(PKG_FILE)

    @pytest.mark.isolation
    def test_no_path_modification(self):
        assert_no_direct_path_modification(PKG_FILE)

    @pytest.mark.isolation
    def test_new_api(self):
        assert_uses_new_api(PKG_FILE)

    @pytest.mark.isolation
    def test_no_direct_pkg_manager(self):
        assert_no_direct_pkg_manager(PKG_FILE)

    @pytest.mark.isolation
    def test_portable_lua_and_libxpkg_only(self):
        src = (REPO_ROOT / PKG_FILE).read_text(encoding="utf-8")
        assert set(re.findall(r'import\("([^"]+)"\)', src)) <= {
            "xim.libxpkg.fs",
            "xim.libxpkg.pkginfo",
            "xim.libxpkg.system",
            "xim.libxpkg.xvm",
        }
        assert not re.search(r"\b(?:path\.|is_host\(|os\.host\(|raise\()", src)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        version = os.environ.get("XLINGS_TEST_VERSION", RELEASE_VERSION)
        assert_install_succeeds(under_test(PKG, version), timeout=300)


class TestVerify:
    @pytest.mark.verify
    def test_version(self):
        cloudquery_bin = _cloudquery_bin()
        proc = subprocess.run(
            [cloudquery_bin, "--telemetry-level", "none", "--no-log-file", "--version"],
            capture_output=True,
            text=True,
            timeout=20,
        )
        out = proc.stdout + proc.stderr
        assert proc.returncode == 0, out
        expected = os.environ.get("XLINGS_TEST_VERSION", RELEASE_VERSION)
        assert expected in out, out

    @pytest.mark.verify
    def test_offline_invalid_config(self, tmp_path):
        config = tmp_path / "invalid.yml"
        config.write_text("kind: invalid\nspec: {}\n", encoding="utf-8")
        proc = subprocess.run(
            [_cloudquery_bin(), "--telemetry-level", "none", "--no-log-file",
             "--cq-dir", str(tmp_path / "plugins"), "validate-config", str(config)],
            cwd=tmp_path,
            capture_output=True,
            text=True,
            timeout=20,
        )
        out = proc.stdout + proc.stderr
        assert proc.returncode != 0, out
        assert "unknown kind invalid" in out, out
        assert not (tmp_path / "plugins").exists(), "config rejection must not download plugins"

    @pytest.mark.verify
    def test_xvm_registered_and_shim(self, monkeypatch):
        if not os.environ.get("XLINGS_TEST_SUBOS"):
            cur_json = Path(xlings_home()) / "subos" / "current" / ".xlings.json"
            monkeypatch.setenv("XLINGS_TEST_SUBOS", "current" if cur_json.is_file() else "default")
        assert_xvm_registered("cloudquery")
        subos = os.environ["XLINGS_TEST_SUBOS"]
        suffix = ".exe" if os.name == "nt" else ""
        shim = Path(xlings_home()) / "subos" / subos / "bin" / f"cloudquery{suffix}"
        assert shim.is_file(), f"missing cloudquery shim in {shim.parent}"
