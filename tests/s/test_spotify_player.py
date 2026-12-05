"""Tests for the Spotify Player xpkg."""
import os
import re
import subprocess
from pathlib import Path

import pytest
from tests.lib.assertions import (
    assert_command_output,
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
    assert_xvm_registered,
)
from tests.lib.platform_utils import skip_if_not, under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "spotify-player"
COMMAND = "spotify_player"
PKG_FILE = "pkgs/s/spotify-player.lua"
VERSION = "0.25.2"
UPSTREAM = "https://github.com/aome510/spotify-player"
RELEASE_ASSETS = {
    "linux": {
        "x86_64": ("x86_64-unknown-linux-gnu.tar.gz", "08b572e0ec4b93418ade1d99703dbd0d2bdd14061babd36ea001153d749a1f4c"),
        "aarch64": ("aarch64-unknown-linux-gnu.tar.gz", "05fc52a25ecdf12c554f3fd567f3caef9e3604df2e49538fff7598b2003a26bb"),
    },
    "macosx": {
        "x86_64": ("x86_64-apple-darwin.tar.gz", "9b7c6fde406c9caa341e1b6f5041627b941f8f7f9f8733b004af8470a2f83937"),
        "aarch64": ("aarch64-apple-darwin.tar.gz", "082de0ed83120804b3e1c2b91b9c21e37dfa111c51593847f52e1a40b6fb9b55"),
    },
    "windows": {
        "x86_64": ("x86_64-pc-windows-msvc.zip", "5ddd441c1572c09c84a253b6fb2a63beb64627a785a88328d2e438a5c29432c9"),
    },
}


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


def hook(content, name):
    match = re.search(rf"^function {name}\(\)\n(.*?)^end$", content, re.M | re.S)
    assert match, f"Missing {name} hook"
    return match.group(1)


class TestStatic:
    @pytest.mark.static
    def test_metadata(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_no_typos(PKG_FILE)
        assert_valid_xvm_node_kinds(meta)
        assert meta.name == PKG
        assert meta.spec == "2"
        assert meta.pkg_type == "package"
        assert meta.programs == [COMMAND]
        assert meta.has_xvm_enable
        assert set(meta.platforms) == set(RELEASE_ASSETS)

    @pytest.mark.static
    def test_release_urls_and_upstream_checksums(self, meta):
        xpm = meta.raw_content.split("    xpm = {", 1)[1].split("\n    },\n}\n", 1)[0]
        assert f'["latest"] = {{ ref = "{VERSION}" }}' in xpm
        for platform, arches in RELEASE_ASSETS.items():
            platform_block = xpm.split(f"        {platform} = {{", 1)[1]
            platform_block = platform_block.split("\n        },", 1)[0]
            for arch, (asset, digest) in arches.items():
                assert f'{arch} = {{' in platform_block
                assert f'{UPSTREAM}/releases/download/v{VERSION}/spotify_player-{asset}' in platform_block
                assert f'sha256 = "{digest}"' in platform_block

    @pytest.mark.static
    def test_autoupdate_matches_all_release_assets(self, meta):
        extension = meta.raw_content.split("    extensions = {", 1)[1].split("    xpm = {", 1)[0]
        assert f'source = "{UPSTREAM}/releases"' in extension
        assert "required = true" in extension
        for platform, arches in RELEASE_ASSETS.items():
            for arch, (asset, _) in arches.items():
                url = f'{UPSTREAM}/releases/download/${{tag}}/spotify_player-{asset}'
                assert re.search(rf"{platform}\s*=\s*\{{[\s\S]*?{arch}\s*=\s*\"{re.escape(url)}\"", extension)

    @pytest.mark.static
    def test_archive_payload_is_checked_and_xvm_routes_the_command(self, meta):
        install = hook(meta.raw_content, "install")
        installed = hook(meta.raw_content, "installed")
        config = hook(meta.raw_content, "config")
        uninstall = hook(meta.raw_content, "uninstall")
        assert 'import("xim.pkgindex.payload")' in meta.raw_content
        assert "payload.unpack{}" in install
        assert 'system.exec("tar -xzf " .. quote(archive) .. " -C " .. quote(dir))' in install
        assert 'payload.require({executable_name()})' in install
        assert 'payload.present({"spotify_player"})' in installed
        assert 'payload.present({"spotify_player.exe"})' in installed
        assert 'xvm.add("spotify_player", { bindir = pkginfo.install_dir() })' in config
        assert 'xvm.remove("spotify_player")' in uninstall

    @pytest.mark.static
    def test_credentials_are_not_managed_by_install_hooks(self, meta):
        for name in ("install", "config", "uninstall"):
            body = hook(meta.raw_content, name)
            assert not re.search(r"\b(?:io\.open|io\.writefile|os\.setenv|os\.addenv)\b", body)
        assert "Spotify API credentials may be needed on first run" in hook(meta.raw_content, "config")
        assert "#authentication" in hook(meta.raw_content, "config")


class TestIsolation:
    @pytest.mark.isolation
    @pytest.mark.parametrize("check", [
        assert_no_exec_xvm,
        assert_no_bashrc_modification,
        assert_no_direct_path_modification,
        assert_no_direct_pkg_manager,
        assert_uses_new_api,
    ])
    def test_isolation_compliance(self, check):
        check(PKG_FILE)

    @pytest.mark.isolation
    def test_import_boundary(self, meta):
        assert set(meta.imports) == {
            "xim.libxpkg.pkginfo", "xim.libxpkg.xvm", "xim.libxpkg.log", "xim.libxpkg.system", "xim.pkgindex.payload",
        }
        assert not re.search(r"\b(?:is_host\(|os\.(?:host|arch|curdir|exists)\(|raise\(|try\s*\{)", meta.raw_content)


class TestIndex:
    @pytest.mark.index
    def test_xim_add(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    @skip_if_not("linux")
    def test_install(self):
        assert_install_succeeds(under_test(PKG))


class TestVerify:
    @pytest.mark.verify
    @skip_if_not("linux")
    def test_version(self):
        assert_command_output(f"{COMMAND} --version", contains=f"{COMMAND} {VERSION}")

    @pytest.mark.verify
    @skip_if_not("linux")
    def test_xvm_registered(self):
        assert_xvm_registered(COMMAND)

    @pytest.mark.verify
    @skip_if_not("linux")
    def test_xvm_shim_runs(self):
        subos = os.environ.get("XLINGS_TEST_SUBOS", "current")
        bindir = Path(xlings_home()) / "subos" / subos / "bin"
        if not bindir.is_dir():
            bindir = bindir.parent.parent / "default" / "bin"
        shim = bindir / COMMAND
        assert shim.is_file(), f"Missing xvm shim: {shim}"

        result = subprocess.run(
            [str(shim), "--version"], capture_output=True, text=True, timeout=30,
        )
        output = result.stdout + result.stderr
        assert result.returncode == 0, output
        assert f"{COMMAND} {VERSION}" in output
