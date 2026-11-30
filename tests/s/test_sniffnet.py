"""Coverage for the upstream Sniffnet AppImages and isolated launcher."""
import re

import pytest

from tests.lib.assertions import (
    assert_command_output,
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
    assert_xvm_registered,
)
from tests.lib.platform_utils import skip_if_not
from tests.lib.xpkg_parser import parse_xpkg

PKG = "sniffnet"
PKG_FILE = "pkgs/s/sniffnet.lua"
VERSION = "1.6.0"
UPSTREAM = "https://github.com/GyulyVGC/sniffnet"
ARCH_ALIASES = {"x86_64": "amd64", "aarch64": "arm64"}
# SHA256 digests published by GitHub for the upstream v1.6.0 release assets.
SHA256 = {
    "x86_64": "0d03ede587bd60f8d1aa84b007476aa8c88e63dd65c9e437fd70ab6ebc494d65",
    "aarch64": "d1ca793773cc17e55f935b17e8803e4cbe93156b5338b3efca8c8e1413abbb4e",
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
        assert meta.name == PKG
        assert meta.spec == "2"
        assert meta.pkg_type == "package"
        assert meta.programs == [PKG]
        assert meta.has_xvm_enable
        assert set(meta.platforms) == {"linux"}
        arches = re.search(r"\barchs\s*=\s*\{([^}]+)\}", meta.raw_content)
        assert arches
        assert set(re.findall(r'"([^"]+)"', arches.group(1))) == set(ARCH_ALIASES)

    @pytest.mark.static
    @pytest.mark.parametrize("field", ["homepage", "repo", "docs", "status", "licenses", "categories", "keywords"])
    def test_recommended_metadata(self, meta, field):
        assert re.search(rf"\b{field}\s*=\s*(?:\{{|\"[^\"]+\")", meta.raw_content)

    @pytest.mark.static
    def test_v2_resource_matrix(self, meta):
        xpm = meta.raw_content.split("    xpm = {", 1)[1].split('\nimport(', 1)[0]
        assert f'["latest"] = {{ ref = "{VERSION}" }}' in xpm
        assert set(re.findall(r'\["([^\"]+)"\]\s*=', xpm)) == {"latest", VERSION}
        assert f'source = "{UPSTREAM}/releases/download/v${{version}}/Sniffnet_LinuxAppImage_${{arch_alias}}.AppImage"' in xpm
        aliases = re.search(r"arch_alias\s*=\s*\{([^}]+)\}", xpm)
        assert aliases
        assert dict(re.findall(r'(\w+)\s*=\s*"([^\"]+)"', aliases.group(1))) == ARCH_ALIASES
        hashes = re.search(r"sha256\s*=\s*\{([^}]+)\}", xpm)
        assert hashes
        assert dict(re.findall(r'(\w+)\s*=\s*"([^\"]+)"', hashes.group(1))) == SHA256
        assert "XLINGS_RES" not in xpm

    @pytest.mark.static
    @pytest.mark.parametrize("arch", ARCH_ALIASES)
    def test_autoupdate_matches_release_assets(self, meta, arch):
        extension = meta.raw_content.split("    extensions = {", 1)[1].split("    xpm = {", 1)[0]
        assert f'source = "{UPSTREAM}/releases"' in extension
        assert "GLOBAL = {" in extension
        assert "CN =" not in extension
        pattern = re.search(rf'{arch}\s*=\s*"([^\"]+)"', extension)
        assert pattern
        url = pattern.group(1).replace("${tag}", f"v{VERSION}")
        assert url == f"{UPSTREAM}/releases/download/v{VERSION}/Sniffnet_LinuxAppImage_{ARCH_ALIASES[arch]}.AppImage"

    @pytest.mark.static
    def test_appimage_and_launcher_are_installed_and_checked(self, meta):
        install = hook(meta.raw_content, "install")
        assert "pkginfo.install_file()" in install
        assert "pkginfo.install_dir()" in install
        assert 'os.cp(archive, dir .. "/sniffnet.AppImage")' in install
        assert 'io.open(dir .. "/bin/sniffnet", "w")' in install
        assert "--appimage-extract-and-run" in install
        assert '\\"$@\\"' in install
        assert "chmod 0755" in install
        for filename in ("sniffnet.AppImage", "bin/sniffnet"):
            assert f'assert(os.isfile(dir .. "/{filename}")' in install
            assert f'os.isfile(dir .. "/{filename}")' in hook(meta.raw_content, "installed")

    @pytest.mark.static
    def test_xvm_registration_and_removal(self, meta):
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)
        assert 'xvm.add("sniffnet", { bindir = pkginfo.install_dir() .. "/bin" })' in hook(meta.raw_content, "config")
        assert 'xvm.remove("sniffnet")' in hook(meta.raw_content, "uninstall")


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
    def test_portable_runtime_boundary(self, meta):
        assert set(meta.imports) == {
            "xim.libxpkg.pkginfo", "xim.libxpkg.xvm",
            "xim.libxpkg.system", "xim.libxpkg.log",
        }
        assert not re.search(r"\b(?:path\.|is_host\(|os\.(?:host|arch|curdir|exists)\(|raise\(|try\s*\{)", meta.raw_content)

    @pytest.mark.isolation
    def test_no_automatic_privilege_escalation(self, meta):
        for name in ("install", "config", "uninstall"):
            body = hook(meta.raw_content, name)
            assert not re.search(r"\b(?:sudo|setcap|pkexec|doas)\b", body)
        assert "https://sniffnet.app/wiki/required-dependencies/" in hook(meta.raw_content, "config")
        assert "native Linux runtime libraries: libpcap, ALSA, fontconfig, and GTK 3" in hook(meta.raw_content, "config")


class TestIndex:
    @pytest.mark.index
    def test_xim_add(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    @skip_if_not("linux")
    def test_install(self):
        assert_install_succeeds(PKG)


class TestVerify:
    @pytest.mark.verify
    @skip_if_not("linux")
    def test_version(self):
        assert_command_output("sniffnet --version", contains=f"sniffnet {VERSION}")

    @pytest.mark.verify
    @skip_if_not("linux")
    def test_xvm_registration(self):
        assert_xvm_registered(PKG)
