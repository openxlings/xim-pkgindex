"""OpenList release asset and isolated CLI packaging tests."""
import os
from pathlib import Path
import re
import shutil
import subprocess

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


ROOT = Path(__file__).resolve().parents[2]
PKG = "openlist"
PKG_FILE = "pkgs/o/openlist.lua"
VERSION = "4.2.10"
ASSETS = {
    "linux": {
        "x86_64": (
            "openlist-linux-musl-amd64.tar.gz",
            "d862094de34f8cca4a57dcee8fb21e4f935fc4fcbd6a561b66ab2e07852e7e82",
        ),
        "aarch64": (
            "openlist-linux-musl-arm64.tar.gz",
            "296f7ea4ccceb1f973b711937c3934e071705588596f4d070afd1a516dae4067",
        ),
    },
    "macosx": {
        "x86_64": (
            "openlist-darwin-amd64.tar.gz",
            "5ec248be32c70ac6e5331b95ad8307827b63fb6a26742d22ce401b8093b491dd",
        ),
        "aarch64": (
            "openlist-darwin-arm64.tar.gz",
            "160f22aba518107bc4523c4b1a27afb6af3b00aed9870ea37505ebca2d4b8ccc",
        ),
    },
    "windows": {
        "x86_64": (
            "openlist-windows-amd64.zip",
            "e5317fb186a541558421ffebd4b0b9579d0292f9e884025f0b85994bbf6c7c81",
        ),
        "aarch64": (
            "openlist-windows-arm64.zip",
            "90a695c3e0b2d18bcae14beeda0828980d75419f7b0d2c0d89d03b5f8e1831e1",
        ),
    },
}
ALIASES = {"x86_64": "amd64", "aarch64": "arm64"}


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


@pytest.fixture(scope="module")
def run_lua():
    lua = shutil.which("lua5.4") or shutil.which("lua")
    assert lua, "Lua is required to evaluate the OpenList recipe"

    def run(source):
        result = subprocess.run(
            [lua, "-", PKG_FILE], input=source, text=True,
            capture_output=True, cwd=ROOT, timeout=10,
        )
        assert result.returncode == 0, result.stdout + result.stderr
        return result.stdout

    return run


@pytest.mark.static
def test_metadata(meta):
    assert_required_fields(meta)
    assert_valid_spec(meta)
    assert_valid_type(meta)
    assert_config_registers_package_name(meta)
    assert_valid_xvm_node_kinds(meta)
    assert_no_typos(PKG_FILE)
    assert meta.name == PKG
    assert meta.spec == "2"
    assert meta.pkg_type == "package"
    assert meta.programs == [PKG]
    assert meta.platforms == {"linux": True, "macosx": True, "windows": True}
    assert meta.has_xvm_enable
    assert meta.has_installed and meta.has_install
    assert meta.has_config and meta.has_uninstall
    for field in ("homepage", "repo", "docs", "licenses", "status", "categories", "keywords"):
        assert re.search(rf"\b{field}\s*=", meta.raw_content), field


@pytest.mark.static
def test_release_assets_and_update_templates(run_lua):
    output = run_lua(r'''
function import() end
assert(loadfile(arg[1]))()
local version = "4.2.10"
local expected = {
    linux = { x86_64 = "openlist-linux-musl-amd64.tar.gz", aarch64 = "openlist-linux-musl-arm64.tar.gz" },
    macosx = { x86_64 = "openlist-darwin-amd64.tar.gz", aarch64 = "openlist-darwin-arm64.tar.gz" },
    windows = { x86_64 = "openlist-windows-amd64.zip", aarch64 = "openlist-windows-arm64.zip" },
}
assert(package.name == "openlist")
assert(#package.archs == 2 and package.archs[1] == "x86_64" and package.archs[2] == "aarch64")
for platform, assets in pairs(expected) do
    local section = assert(package.xpm[platform], platform)
    assert(section.latest.ref == version, platform)
    local resource = assert(section[version], platform .. " version")
    for arch, asset in pairs(assets) do
        local alias = arch == "x86_64" and "amd64" or "arm64"
        assert(resource.arch_alias[arch] == alias, platform .. " alias " .. arch)
        local digest = assert(resource.sha256[arch], platform .. " SHA256 " .. arch)
        local url = section.source:gsub("%${version}", version):gsub("%${arch_alias}", alias)
        local expected_url = "https://github.com/OpenListTeam/OpenList/releases/download/v" .. version .. "/" .. asset
        assert(url == expected_url, platform .. " URL " .. arch .. ": " .. url)
        local update = package.extensions.autoupdate.resources.GLOBAL.url[platform][arch]
        assert(update:gsub("%${tag}", "v" .. version) == expected_url, platform .. " updater URL " .. arch)
        print(platform .. "\t" .. arch .. "\t" .. alias .. "\t" .. version .. "\t" .. asset .. "\t" .. digest)
    end
    for arch in pairs(resource.sha256) do assert(assets[arch], platform .. " undeclared hash " .. arch) end
end
for platform in pairs(package.xpm) do assert(expected[platform], "unexpected platform " .. platform) end
''')
    rows = [line.split("\t") for line in output.splitlines()]
    assert len(rows) == sum(len(arches) for arches in ASSETS.values())
    for platform, arch, alias, version, asset, digest in rows:
        assert version == VERSION
        assert platform in ASSETS and arch in ASSETS[platform]
        assert alias == ALIASES[arch]
        expected_asset, expected_digest = ASSETS[platform][arch]
        assert asset == expected_asset
        assert re.fullmatch(r"[0-9a-f]{64}", digest)
        assert digest == expected_digest


@pytest.mark.static
def test_flat_archive_install_and_xvm_hooks(meta):
    source = meta.raw_content
    assert 'return archive:match("%.zip$") and "openlist.exe" or "openlist"' in source
    assert "payload.unpack{}" in source
    assert 'assert(os.isfile(exe), "openlist: release archive is missing " .. exe)' in source
    assert 'system.exec(string.format(\'chmod +x "%s"\'' in source
    assert "payload.require({exe})" in source
    assert 'xvm.add("openlist", { bindir = dir })' in source
    assert 'xvm.remove("openlist")' in source


@pytest.mark.isolation
def test_subos_compliance(meta):
    for check in (
        assert_no_bashrc_modification,
        assert_no_direct_path_modification,
        assert_no_direct_pkg_manager,
        assert_no_exec_xvm,
        assert_uses_new_api,
    ):
        check(PKG_FILE)
    assert set(meta.imports) <= {
        "xim.libxpkg.pkginfo", "xim.libxpkg.system", "xim.libxpkg.xvm",
        "xim.pkgindex.payload",
    }
    assert not re.search(
        r"\b(?:path\.|is_host\(|try\s*\{|raise\(|os\.(?:host|arch|curdir|exists|execv|files)\()",
        meta.raw_content,
    )


@pytest.mark.index
def test_index_registration():
    assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test(PKG), timeout=300)


@pytest.fixture
def openlist(tmp_path):
    suffix = ".exe" if os.name == "nt" else ""
    subos = Path(xlings_home()) / "subos"
    name = os.environ.get("XLINGS_TEST_SUBOS", "default")
    shim = subos / name / "bin" / (PKG + suffix)
    assert shim.is_file(), f"Missing OpenList shim: {shim}"

    env = {key: value for key, value in os.environ.items() if not key.startswith("OPENLIST_")}
    env.update(HOME=str(tmp_path), USERPROFILE=str(tmp_path), XDG_CONFIG_HOME=str(tmp_path / "config"))
    data_dir = tmp_path / "openlist-data"

    def run(*args):
        return subprocess.run(
            [str(shim), "--data", str(data_dir), *args], cwd=tmp_path,
            env=env, capture_output=True, text=True, encoding="utf-8", timeout=30,
        )

    return run, data_dir


class TestVerify:
    @pytest.mark.verify
    def test_version_without_starting_service_or_writing_data(self, openlist):
        run, data_dir = openlist
        result = run("version")
        assert result.returncode == 0, result.stdout + result.stderr
        expected = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        assert f"Version: v{expected}" in result.stdout, result.stdout
        assert not data_dir.exists(), "version probe unexpectedly initialized OpenList data"
