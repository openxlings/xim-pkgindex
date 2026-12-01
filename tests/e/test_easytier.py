"""Static, isolated and offline CLI checks for EasyTier."""
import os
from pathlib import Path
import re
import shutil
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
def _run_lua(script, *args):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter is unavailable")
    return subprocess.run([lua, "-", *args], input=script, text=True,
                          capture_output=True, check=True).stdout


from tests.lib.platform_utils import skip_if_not, under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "easytier"
PKG_FILE = "pkgs/e/easytier.lua"
VERSION = "2.6.4"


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
        assert set(meta.platforms) == {"linux", "macosx", "windows"}
    @pytest.mark.static
    def test_arch_hash_matrix_and_official_urls(self):
        _run_lua(
            '''
import = function() end
dofile(arg[1])
local expected = {
    linux = { x86_64 = "61b659eaedba658fa66fe47d17e1426cdd77e5d02fa15fed447bb4357c09dfd6",
              aarch64 = "f533ec25a7ea714e09f645615012200278058525795cc3bb690ff011aec1a70f" },
    macosx = { x86_64 = "89fc28a6e6995259d76ce3f11775220e8a21c760e94df91a6a9db30a69b6982e",
               aarch64 = "4be1882d1aa36d31c1d6ba0596f2cf8a097e371f8da124212324b2e0f8df7e4b" },
    windows = { x86_64 = "27af91e270e554709b048bd32327fefd2dfce5062ae1e8701af7550c6f525f84",
                aarch64 = "37023f8a3451c9234b17ee2089a03dc344ce90d803b5b359cb6c46682b0549b4" },
}
for platform, arches in pairs(expected) do
    assert(package.xpm[platform].latest.ref == "2.6.4")
    for arch, digest in pairs(arches) do
        local entry = package.xpm[platform]["2.6.4"][arch]
        assert(entry.sha256 == digest)
        assert(entry.url:match("github.com/EasyTier/EasyTier/releases/download/v2.6.4/"))
        assert(entry.url:match("%.zip$"))
    end
end
local win = package.xpm.windows["2.6.4"].aarch64.url
assert(win:match("windows%-arm64%-v2.6.4%.zip$"))
local auto = package.extensions.autoupdate.resources.GLOBAL.url
assert(auto.windows.aarch64:match("windows%-arm64%-${tag}%.zip$"))
''', PKG_FILE)

    @pytest.mark.static
    def test_hooks_are_present(self, meta):
        assert meta.has_install and meta.has_installed
        assert meta.has_config and meta.has_uninstall

    @pytest.mark.static
    def test_isolation_contract(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        source = Path(PKG_FILE).read_text(encoding="utf-8")
        assert not re.search(r"\b(?:path\.|is_host\(|os\.host\(|raise\()", source)


class TestIndex:
    @pytest.mark.index
    def test_registration(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    @skip_if_not("linux")
    def test_install(self):
        assert_install_succeeds(under_test(PKG, VERSION), timeout=180)


class TestVerify:
    def _shim(self, name):
        bindir = Path(xlings_home()) / "subos" / os.environ.get("XLINGS_TEST_SUBOS", "current") / "bin"
        if not bindir.is_dir():
            bindir = bindir.parent.parent / os.environ.get("XLINGS_TEST_SUBOS", "default") / "bin"
        shim = bindir / name
        assert shim.is_file(), f"missing EasyTier shim: {shim}"
        return shim

    @pytest.mark.verify
    @skip_if_not("linux")
    def test_xvm_registration_and_offline_help(self):
        for name in (PKG, "easytier-cli", "easytier-core"):
            assert_xvm_registered(name)
        for name in ("easytier-cli", "easytier-core"):
            result = subprocess.run(
                [str(self._shim(name)), "--help"],
                capture_output=True,
                text=True,
                timeout=30,
                check=True,
            )
            assert "Usage:" in result.stdout

