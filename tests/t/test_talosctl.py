"""Tests for the standalone talosctl client package (never contacts a node)."""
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

PKG = "talosctl"
PKG_FILE = "pkgs/t/talosctl.lua"
VERSION = "1.14.7"
ROOT = Path(__file__).resolve().parents[2]
# Official v1.14.7 sha256sum.txt; all six raw files were downloaded and checked.
ASSETS = {
    ("linux", "x86_64"): ("talosctl-linux-amd64", "823deb86e20d79f08d000b266e63e4bffc772ee80364ce405bad5659bcacfb18"),
    ("linux", "aarch64"): ("talosctl-linux-arm64", "b5537c9e59ab60c763bee9ab476bf936ecd400799ff670e1f1e8e19182f8233a"),
    ("macosx", "x86_64"): ("talosctl-darwin-amd64", "a3e375d001ea04e9b4161eb9976ab14abd4e77957e9b6d33e894a41a7c6152eb"),
    ("macosx", "aarch64"): ("talosctl-darwin-arm64", "7eb6696ead7f6b1a2451fc50f022f4634cdaf7298af963e13c290c5583e185b9"),
    ("windows", "x86_64"): ("talosctl-windows-amd64.exe", "7dcc418ffbd8a42a340a469c092ada4df38a0c980ec89e41fbc2009da3634743"),
    ("windows", "aarch64"): ("talosctl-windows-arm64.exe", "2ee3d3bb8c91237f818dd178ef51a378ab80f4c0b75fb8d67c5f2233706af6ae"),
}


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
        assert meta.programs == [PKG]
        assert meta.has_installed and meta.has_install and meta.has_uninstall
        assert_config_registers_package_name(meta)

    @pytest.mark.static
    def test_official_matrix_and_autoupdate(self):
        lua = shutil.which("lua5.4") or shutil.which("lua")
        if not lua:
            pytest.skip("Lua is required to evaluate the resource matrix")
        result = subprocess.run(
            [lua, "-", str(ROOT / PKG_FILE), VERSION],
            input='''
import = function() end
dofile(arg[1])
assert(package.ci == nil, "ci.mirror superseded by explicit CN legs")
assert(package.xvm_enable == true)
assert(package.ci == nil, "ci.mirror superseded by explicit CN legs")
for _, p in ipairs({", l, i, n, u, x, ", ,,  , ", m, a, c, o, s, x, ", ,,  , ", w, i, n, d, o, w, s, "}) do
    assert(package.xpm[p].source and package.xpm[p].source.CN, "CN leg on " .. p)
end
assert(#package.archs == 2)
assert(package.archs[1] == "x86_64" and package.archs[2] == "aarch64")
local auto = package.extensions.autoupdate
assert(auto.source == "https://github.com/siderolabs/talos/releases")
assert(auto.resources.CN == nil)
local count = 0
for plat, sec in pairs(package.xpm) do
    count = count + 1
    assert(sec.latest.ref == arg[2] and sec.deps == nil)
    for arch, hash in pairs(sec[arg[2]].sha256) do
        local alias = assert(sec[arg[2]].arch_alias[arch])
        assert(alias == ({x86_64 = "amd64", aarch64 = "arm64"})[arch])
        local url = sec.source.GLOBAL:gsub("%${version}", arg[2]):gsub("%${arch_alias}", alias)
        local template = assert(auto.resources.GLOBAL.url[plat][arch])
        assert(template:gsub("%${tag}", "v" .. arg[2]) == url)
        print(plat .. "\\t" .. arch .. "\\t" .. url .. "\\t" .. hash)
    end
end
assert(count == 3)
''',
            capture_output=True, text=True, check=True, cwd=ROOT,
        )
        actual = {}
        for line in result.stdout.splitlines():
            plat, arch, url, digest = line.split("\t")
            name, expected_digest = ASSETS[(plat, arch)]
            assert url == f"https://github.com/siderolabs/talos/releases/download/v{VERSION}/{name}"
            assert digest == expected_digest
            actual[(plat, arch)] = digest
        assert set(actual) == set(ASSETS)

    @pytest.mark.static
    def test_portable_apis(self, meta):
        for module in meta.imports:
            assert module.startswith("xim.libxpkg.") or module == "xim.pkgindex.payload"
        code = re.sub(r"--[^\n]*", "", meta.raw_content)
        for pattern in (r"\bpath\.", r"\bos\.host\s*\(", r"\bos\.arch\s*\(",
                        r"\bis_host\s*\(", r"\btry\s*\{", r"\braise\s*\("):
            assert not re.search(pattern, code), pattern
        assert 'payload.present(required_files())' in code
        assert 'payload.require(files)' in code


class TestIsolation:
    @pytest.mark.isolation
    @pytest.mark.parametrize("check", [
        assert_no_bashrc_modification, assert_no_direct_path_modification,
        assert_no_direct_pkg_manager, assert_no_exec_xvm, assert_uses_new_api,
    ])
    def test_subos_compliance(self, check):
        check(PKG_FILE)


class TestIndex:
    @pytest.mark.index
    def test_register_in_throwaway_home(self, tmp_path, monkeypatch):
        monkeypatch.setenv("XLINGS_HOME", str(tmp_path / "xlings"))
        assert_xim_add_succeeds(PKG_FILE)
        local = tmp_path / "xlings/data/xim-pkgindex-local"
        shutil.copytree(ROOT / "libs", local / "libs", dirs_exist_ok=True)
        result = subprocess.run(["xlings", "search", PKG, "--agent"],
                                capture_output=True, text=True, timeout=45)
        assert result.returncode == 0, result.stderr
        assert f"local:{PKG}" in result.stdout


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test(PKG, VERSION), timeout=300)


class TestVerify:
    @pytest.mark.verify
    def test_offline_client_and_help(self, tmp_path):
        exe = PKG + (".exe" if os.name == "nt" else "")
        home = Path(xlings_home())
        shim = next((home / "subos" / subos / "bin" / exe
                     for subos in ("current", "default")
                     if (home / "subos" / subos / "bin" / exe).exists()), None)
        assert shim is not None, "talosctl shim is missing"
        env = dict(os.environ, HOME=str(tmp_path), USERPROFILE=str(tmp_path),
                   TALOSCONFIG=str(tmp_path / "talosconfig"))
        for args in (["version", "--client"], ["--help"]):
            result = subprocess.run([str(shim), *args], capture_output=True,
                                    text=True, timeout=30, env=env)
            assert result.returncode == 0, result.stdout + result.stderr
            if args[0] == "version":
                assert f"v{VERSION}" in result.stdout
            else:
                assert "Usage:" in result.stdout and "talosctl" in result.stdout
        assert not (tmp_path / "talosconfig").exists()
