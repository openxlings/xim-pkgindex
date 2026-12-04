"""Tailspin's official five-target release and actual tspin command."""
import os
import re
import subprocess

import pytest

from tests.lib.assertions import (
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
from tests.lib.platform_utils import under_test
from tests.lib.xpkg_parser import parse_xpkg

PKG = "tailspin"
PKG_FILE = "pkgs/t/tailspin.lua"
VERSION = "7.0.0"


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
        assert_no_typos(PKG_FILE)
        assert meta.spec == "2"
        assert meta.name == PKG
        assert meta.programs == ["tspin"]
        assert meta.has_xvm_enable
        assert meta.has_installed and meta.has_install
        assert meta.has_config and meta.has_uninstall

    @pytest.mark.static
    def test_official_resource_matrix(self, meta):
        xpm = meta.raw_content.split("    xpm = {", 1)[1].split("\n}\n", 1)[0]
        blocks = re.findall(
            r"^        (linux|macosx|windows) = \{(.*?)^        \},",
            xpm,
            re.MULTILINE | re.DOTALL,
        )
        targets = {
            "linux": ("unknown-linux-musl.tar.gz", {"x86_64", "aarch64"}),
            "macosx": ("apple-darwin.tar.gz", {"x86_64", "aarch64"}),
            "windows": ("pc-windows-msvc.zip", {"x86_64"}),
        }
        assert {platform for platform, _ in blocks} == set(targets)
        for platform, block in blocks:
            suffix, archs = targets[platform]
            source = re.search(r'source = "([^"]+)"', block).group(1)
            assert source == (
                "https://github.com/bensadeh/tailspin/releases/download/"
                "${version}/tailspin-${arch}-" + suffix
            )
            assert f'["latest"] = {{ ref = "{VERSION}" }}' in block
            assert f'["{VERSION}"] = {{' in block
            hashes = re.findall(r'(x86_64|aarch64) = "([0-9a-f]{64})"', block)
            assert {arch for arch, _ in hashes} == archs
            assert len(hashes) == len(archs)
            for arch in archs:
                assert (
                    "https://github.com/bensadeh/tailspin/releases/download/"
                    f"${{tag}}/tailspin-{arch}-{suffix}"
                ) in meta.raw_content

    @pytest.mark.static
    def test_payload_and_registration_contract(self, meta):
        source = meta.raw_content
        assert 'import("xim.pkgindex.payload")' in source
        assert 'payload.present({"tspin"})' in source
        assert 'payload.present({"tspin.exe"})' in source
        assert 'payload.require({is_windows and "tspin.exe" or "tspin"})' in source
        assert 'xvm.add("tspin", {bindir = pkginfo.install_dir()})' in source
        assert 'xvm.remove("tspin")' in source


class TestIsolation:
    @pytest.mark.isolation
    @pytest.mark.parametrize("assertion", [
        assert_no_exec_xvm,
        assert_no_bashrc_modification,
        assert_no_direct_path_modification,
        assert_uses_new_api,
        assert_no_direct_pkg_manager,
    ])
    def test_subos_compliance(self, assertion):
        assertion(PKG_FILE)

    @pytest.mark.isolation
    def test_portable_hook_api(self, meta):
        assert all(
            module.startswith("xim.libxpkg.") or module == "xim.pkgindex.payload"
            for module in meta.imports
        )
        assert not re.search(
            r"\b(?:path\.|os\.(?:host|arch|curdir|exists|execv)\(|raise\(|try\s*\{)",
            meta.raw_content,
        )


class TestIndex:
    @pytest.mark.index
    def test_xim_add(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test(PKG, VERSION))


class TestVerify:
    @pytest.mark.verify
    def test_version(self):
        result = subprocess.run(
            ["tspin", "--version"], capture_output=True, text=True,
            encoding="utf-8", timeout=15, check=True,
        )
        assert VERSION in result.stdout

    @pytest.mark.verify
    def test_xvm_registered(self):
        assert_xvm_registered("tspin")

    @pytest.mark.verify
    def test_highlight_local_log_without_pager(self, tmp_path):
        log = tmp_path / "application.log"
        original = "2026-11-29 ERROR request=42 peer=127.0.0.1 ready=true\n"
        log.write_text(original, encoding="utf-8")
        env = {
            **os.environ,
            "HOME": str(tmp_path),
            "XDG_CONFIG_HOME": str(tmp_path / "config"),
            "APPDATA": str(tmp_path / "config"),
            "TAILSPIN_PAGER": "tailspin-test-must-not-launch-a-pager [FILE]",
        }
        for key in ("TAILSPIN_THEME", "TAILSPIN_EXTRAS", "NO_COLOR"):
            env.pop(key, None)
        result = subprocess.run(
            ["tspin", "--print", "--enable", "keywords,numbers", str(log)],
            stdin=subprocess.DEVNULL,
            capture_output=True,
            text=True,
            encoding="utf-8",
            timeout=15,
            env=env,
            check=True,
        )
        assert "\x1b[" in result.stdout, "expected ANSI-highlighted log output"
        assert re.sub(r"\x1b\[[0-9;]*m", "", result.stdout) == original
