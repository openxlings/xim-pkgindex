"""Kubebuilder metadata, isolation, payload and offline CLI checks."""
import os
from pathlib import Path
import re
import shutil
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
from tests.lib.platform_utils import under_test, xlings_home, xpkgs_dir
from tests.lib.xpkg_parser import parse_xpkg

PKG = "kubebuilder"
PKG_FILE = "pkgs/k/kubebuilder.lua"
VERSION = "4.16.0"
REPO = Path(__file__).resolve().parents[2]


def _run_xlings(*args, timeout=180):
    suffix = ".exe" if os.name == "nt" else ""
    binary = Path(xlings_home()) / "bin" / ("xlings" + suffix)
    command = str(binary) if binary.is_file() else shutil.which("xlings")
    assert command, "xlings is required for package index and lifecycle checks"
    result = subprocess.run(
        [command, *args], capture_output=True, text=True, encoding="utf-8",
        errors="replace", timeout=timeout,
    )
    output = result.stdout + result.stderr
    assert result.returncode == 0 and "[error]" not in output.lower(), output
    return output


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
        assert meta.name == PKG and meta.spec == "2"
        assert set(meta.platforms) == {"linux", "macosx"}

    @pytest.mark.static
    def test_registration(self, meta):
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)
        assert meta.programs == [PKG] and meta.has_xvm_enable

    @pytest.mark.static
    def test_resource_matrix(self):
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
assert(auto.resources.GLOBAL.required == true and auto.resources.CN == nil)
assert(package.archs[1] == "x86_64" and package.archs[2] == "aarch64")
assert(package.xpm.windows == nil)
for _, platform in ipairs({"linux", "macosx"}) do
    local p = assert(package.xpm[platform])
    assert(p.latest.ref == version and p.deps == nil)
    local v = assert(p[version])
    for _, arch in ipairs(package.archs) do
        local hash = assert(v.sha256[arch])
        assert(#hash == 64 and hash:match("^%x+$"))
        local url = p.source:gsub("%${version}", version)
            :gsub("%${arch_alias}", v.arch_alias[arch])
        local update = assert(auto.resources.GLOBAL.url[platform][arch])
            :gsub("%${tag}", "v" .. version)
        assert(url == update, platform .. "/" .. arch .. " URL mismatch")
    end
end
''',
            text=True, capture_output=True, cwd=REPO, timeout=15,
        )
        assert result.returncode == 0, result.stdout + result.stderr


class TestIsolation:
    @pytest.mark.isolation
    @pytest.mark.parametrize("check", [
        assert_no_exec_xvm, assert_no_bashrc_modification,
        assert_no_direct_path_modification, assert_no_direct_pkg_manager,
        assert_uses_new_api,
    ])
    def test_isolation(self, check):
        check(PKG_FILE)

    @pytest.mark.isolation
    def test_portable_runtime(self, meta):
        assert set(meta.imports) <= {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.xvm",
            "xim.pkgindex.payload", "xim.pkgindex.shell",
        }
        assert not re.search(
            r'\b(?:path\.|is_host\(|os\.(?:host|arch|curdir|execv)\(|raise\()',
            meta.raw_content,
        )


class TestIndex:
    @pytest.mark.index
    def test_register_and_search(self):
        _run_xlings("config", "--add-xpkg", str(REPO / PKG_FILE), "--agent", timeout=45)
        assert PKG in _run_xlings("search", PKG, "--agent")


class TestLifecycle:
    @pytest.mark.lifecycle
    @pytest.mark.skipif(os.name == "nt", reason="Upstream has no native Windows binary")
    def test_install(self):
        output = _run_xlings("install", under_test(PKG), "--yes", "--agent")
        assert "installed" in output.lower(), output


@pytest.mark.skipif(os.name == "nt", reason="Upstream has no native Windows binary")
class TestVerify:
    def _run(self, *args):
        base = Path(xlings_home()) / "subos"
        bindir = base / os.environ.get("XLINGS_TEST_SUBOS", "current") / "bin"
        if not bindir.is_dir():
            bindir = base / "default" / "bin"
        shim = bindir / PKG
        assert shim.is_file(), f"Missing installed Kubebuilder shim: {shim}"
        result = subprocess.run(
            [str(shim), *args], capture_output=True, text=True,
            encoding="utf-8", timeout=30,
        )
        assert result.returncode == 0, result.stdout + result.stderr
        return result.stdout

    @pytest.mark.verify
    def test_version(self):
        assert os.environ.get("XLINGS_TEST_VERSION", VERSION) in self._run("version")

    @pytest.mark.verify
    def test_payload(self):
        version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        roots = list(Path(xpkgs_dir()).glob(f"*-x-{PKG}/{version}"))
        assert any((root / PKG).is_file() and os.access(root / PKG, os.X_OK)
                   for root in roots), f"Kubebuilder executable missing: {roots}"

    @pytest.mark.verify
    def test_offline_completion(self):
        script = self._run("completion", "bash")
        assert "__kubebuilder" in script
        assert "complete " in script and "kubebuilder" in script

    @pytest.mark.verify
    def test_init_help(self):
        output = self._run("init", "--help")
        assert "--domain" in output and "--repo" in output
