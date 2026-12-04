"""Lego recipe contracts and offline-only installed-client smoke tests."""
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

PKG = "lego"
PKG_FILE = "pkgs/l/lego.lua"
VERSION = "5.8.2"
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
        assert_no_typos(PKG_FILE)
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)
        assert meta.spec == "2"
        assert meta.name == PKG
        assert meta.programs == [PKG]
        assert set(meta.platforms) == {"linux", "macosx", "windows"}
        assert meta.has_installed and meta.has_install and meta.has_config and meta.has_uninstall

    @pytest.mark.static
    def test_complete_resource_matrix_and_update_urls(self):
        lua = shutil.which("lua5.4") or shutil.which("lua")
        if not lua:
            pytest.skip("Lua interpreter is unavailable")
        result = subprocess.run(
            [lua, "-", str(REPO / PKG_FILE)],
            input='''
import = function() end
dofile(arg[1])
assert(#package.archs == 2)
assert(package.archs[1] == "x86_64" and package.archs[2] == "aarch64")
local auto = assert(package.extensions.autoupdate)
assert(auto.source == "https://github.com/go-acme/lego/releases")
assert(auto.resources.CN == nil)
for _, platform in ipairs({"linux", "macosx", "windows"}) do
    local section = assert(package.xpm[platform])
    assert(not section.deps, "portable binaries need no packaged runtime")
    local version = assert(section.latest.ref)
    local release = assert(section[version])
    local count = 0
    -- the template form keeps an alias and a digest table; the updater's explicit form a url and a digest per architecture
    for _, arch in ipairs(package.archs) do
        if (release.sha256 and release.sha256[arch]) or (release[arch] and release[arch].sha256) then count = count + 1 end
    end
    assert(count == 2, "each platform must cover both architectures")
    for _, arch in ipairs(package.archs) do
        local url, digest
        if release.arch_alias then
            url = section.source.GLOBAL:gsub("%${version}", version)
                :gsub("%${arch_alias}", assert(release.arch_alias[arch]))
            digest = assert(release.sha256[arch])
        else
            url, digest = assert(release[arch].url), assert(release[arch].sha256)
        end
        local update = assert(auto.resources.GLOBAL.url[platform][arch])
            :gsub("%${tag}", "v" .. version):gsub("%${version}", version)
        assert(url == update, "runtime/update resource mismatch")
        print(table.concat({platform, arch, version, url, digest}, "\t"))
    end
end
''',
            cwd=REPO,
            text=True,
            capture_output=True,
            check=True,
            timeout=10,
        )
        rows = [line.split("\t") for line in result.stdout.splitlines()]
        assert len(rows) == 6
        hashes = set()
        for platform, arch, version, url, digest in rows:
            assert version == VERSION
            upstream_os = "darwin" if platform == "macosx" else platform
            upstream_arch = {"x86_64": "amd64", "aarch64": "arm64"}[arch]
            extension = "zip" if platform == "windows" else "tar.gz"
            assert url == (
                f"https://github.com/go-acme/lego/releases/download/v{VERSION}/"
                f"lego_v{VERSION}_{upstream_os}_{upstream_arch}.{extension}"
            )
            assert re.fullmatch(r"[0-9a-f]{64}", digest)
            hashes.add(digest)
        assert len(hashes) == 6


class TestIsolation:
    @pytest.mark.isolation
    @pytest.mark.parametrize("check", [
        assert_no_exec_xvm,
        assert_no_bashrc_modification,
        assert_no_direct_path_modification,
        assert_no_direct_pkg_manager,
        assert_uses_new_api,
    ])
    def test_isolation(self, check):
        check(PKG_FILE)

    @pytest.mark.isolation
    def test_portable_api_boundary(self, meta):
        assert set(meta.imports) == {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.xvm",
            "xim.pkgindex.payload", "xim.pkgindex.shell",
        }
        assert not re.search(r"\b(?:path\.|is_host\(|os\.host\(|raise\()", meta.raw_content)


class TestIndex:
    @pytest.mark.index
    def test_register(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test(PKG), timeout=180)


class TestVerify:
    @pytest.mark.verify
    @pytest.mark.parametrize(("args", "expected"), [
        (("--version",), "lego version"),
        (("--help",), "ACME client written in Go"),
        (("dnshelp",), "Supported DNS providers:"),
        (("dnshelp", "-c", "cloudflare"), "Configuration for Cloudflare."),
    ])
    def test_offline_commands(self, tmp_path, args, expected):
        home = Path(xlings_home())
        subos = os.environ.get("XLINGS_TEST_SUBOS", "current")
        bindir = home / "subos" / subos / "bin"
        if not bindir.is_dir():
            bindir = home / "subos" / "default" / "bin"
        shim = bindir / ("lego.exe" if os.name == "nt" else "lego")
        assert shim.is_file(), f"Missing installed shim: {shim}"
        env = {key: value for key, value in os.environ.items() if not key.startswith("LEGO_")}
        env.update(HOME=str(tmp_path), USERPROFILE=str(tmp_path))
        result = subprocess.run(
            [str(shim), *args],
            cwd=tmp_path,
            env=env,
            stdin=subprocess.DEVNULL,
            capture_output=True,
            text=True,
            encoding="utf-8",
            timeout=15,
        )
        output = result.stdout + result.stderr
        assert result.returncode == 0, output
        assert expected in output, output
        if args == ("--version",):
            assert f"lego version {os.environ.get('XLINGS_TEST_VERSION', VERSION)} " in output
        if args == ("dnshelp",):
            assert "cloudflare" in output and "route53" in output
        assert not list(tmp_path.iterdir()), "Offline commands must not create accounts or certificates"
