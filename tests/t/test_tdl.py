"""tdl recipe contract and offline, credential-free native smoke tests."""
import json
import os
from pathlib import Path
import re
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
    assert_xim_add_succeeds,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "tdl"
PKG_FILE = "pkgs/t/tdl.lua"
VERSION = "0.20.4"


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


@pytest.mark.static
class TestStatic:
    def test_metadata(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_no_typos(PKG_FILE)
        assert meta.name == PKG
        assert meta.spec == "2"
        assert meta.programs == [PKG]
        assert meta.has_xvm_enable
        assert meta.has_installed and meta.has_install and meta.has_uninstall
        assert_config_registers_package_name(meta)
        assert 'licenses = {"AGPL-3.0"}' in meta.raw_content

    def test_official_complete_matrix(self, meta):
        source = meta.raw_content
        assert set(meta.platforms) == {"linux", "macosx", "windows"}
        resources = source.split("    xpm = {", 1)[1].split('\nimport(', 1)[0]
        assert len(re.findall(r'"[a-f0-9]{64}"', resources)) == 6
        assert resources.count('["latest"] = { ref = "' + VERSION + '" }') == 3
        for platform, suffix in (("Linux", "tar.gz"), ("MacOS", "tar.gz"), ("Windows", "zip")):
            base = "https://github.com/iyear/tdl/releases/download/"
            assert base + "v${version}/tdl_" + platform + "_${arch_alias}." + suffix in resources
            for arch in ("64bit", "arm64"):
                assert base + "${tag}/tdl_" + platform + "_" + arch + "." + suffix in source
        assert "xlings-res" not in source


@pytest.mark.isolation
class TestIsolation:
    @pytest.mark.parametrize("check", [
        assert_no_exec_xvm,
        assert_no_bashrc_modification,
        assert_no_direct_path_modification,
        assert_no_direct_pkg_manager,
        assert_uses_new_api,
    ])
    def test_isolation(self, check):
        check(PKG_FILE)

    def test_native_api_boundary(self, meta):
        assert set(meta.imports) == {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.system",
            "xim.libxpkg.xvm", "xim.pkgindex.payload",
        }
        assert not re.search(r"\b(?:path\.|is_host\(|os\.host\(|raise\()", meta.raw_content)


@pytest.mark.index
class TestIndex:
    def test_register(self):
        assert_xim_add_succeeds(PKG_FILE)


def _payload_dir():
    namespace = under_test(PKG).split(":", 1)[0]
    version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
    return Path(xlings_home()) / "data" / "xpkgs" / f"{namespace}-x-{PKG}" / version


def _shim():
    root = Path(xlings_home()) / "subos"
    subos = os.environ.get("XLINGS_TEST_SUBOS")
    candidates = [root / subos] if subos else [root / "current", root / "default"]
    suffix = ".exe" if os.name == "nt" else ""
    for candidate in candidates:
        path = candidate / "bin" / (PKG + suffix)
        if path.is_file():
            return path
    pytest.fail(f"No tdl shim in {candidates}")


def _run(tmp_path, *args):
    env = os.environ.copy()
    for key in ("HOME", "USERPROFILE", "APPDATA", "LOCALAPPDATA", "XDG_CONFIG_HOME", "XDG_CACHE_HOME", "XDG_DATA_HOME"):
        env[key] = str(tmp_path)
    result = subprocess.run(
        [str(_shim()), *args], cwd=tmp_path, env=env,
        capture_output=True, text=True, encoding="utf-8", timeout=20,
    )
    assert result.returncode == 0, result.stdout + result.stderr
    return result.stdout + result.stderr


@pytest.mark.lifecycle
class TestLifecycle:
    def test_install(self):
        assert_install_succeeds(under_test(PKG), timeout=180)
        suffix = ".exe" if os.name == "nt" else ""
        for name in (PKG + suffix, "LICENSE", "README.md", "README_zh.md"):
            assert (_payload_dir() / name).is_file(), name


@pytest.mark.verify
class TestVerify:
    def test_version(self, tmp_path):
        expected = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        assert f"Version: {expected}" in _run(tmp_path, "version")

    def test_help(self, tmp_path):
        assert "Telegram Downloader" in _run(tmp_path, "--help")

    def test_offline_completion(self, tmp_path):
        completion = _run(tmp_path, "completion", "bash")
        assert "bash completion V2 for tdl" in completion
        assert "__start_tdl" in completion

    def test_license_and_registration(self):
        license_text = (_payload_dir() / "LICENSE").read_text(encoding="utf-8")
        assert "GNU AFFERO GENERAL PUBLIC LICENSE" in license_text
        subos = _shim().parent.parent
        workspace = json.loads((subos / ".xlings.json").read_text(encoding="utf-8"))["workspace"]
        node = workspace[PKG]
        assert node["active"] in node["installed"]
