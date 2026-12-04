"""Tests for the Kubescape package."""
import os
import shutil
from pathlib import Path
import subprocess

import pytest

from tests.lib.assertions import (
    assert_config_registers_package_name,
    assert_install_succeeds,
    assert_no_bashrc_modification,
    assert_no_direct_path_modification,
    assert_no_exec_xvm,
    assert_no_typos,
    assert_valid_spec,
    assert_xim_add_succeeds,
    assert_xvm_registered,
    assert_no_direct_pkg_manager,
    assert_required_fields,
    assert_uses_new_api,
    assert_valid_type,
    assert_valid_xvm_node_kinds,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "kubescape"
PKG_FILE = "pkgs/k/kubescape.lua"
REPO = Path(__file__).resolve().parents[2]


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_package_metadata(self, meta):
        assert_valid_spec(meta)
        assert_required_fields(meta)
        assert_valid_type(meta)
        assert_valid_xvm_node_kinds(meta)
        assert meta.name == PKG
        assert meta.spec == "2"
        assert meta.programs == ["kubescape"]
        assert {"linux", "macosx", "windows"}.issubset(meta.platforms)
        assert_config_registers_package_name(meta)
        assert_no_typos(PKG_FILE)

    @pytest.mark.static
    def test_resource_resolution(self):
        lua = shutil.which("lua5.4") or shutil.which("lua")
        assert lua, "Lua is required to resolve the resource matrix"
        result = subprocess.run(
            [lua, "-", PKG_FILE], cwd=REPO, check=True,
            capture_output=True, text=True, timeout=10,
            input='''
import = function() end
dofile(arg[1])
for _, platform in ipairs({"linux", "macosx", "windows"}) do
    local section = assert(package.xpm[platform])
    local version = assert(section.latest.ref)
    local entry = assert(section[version])
    for _, arch in ipairs({"x86_64", "aarch64"}) do
        local hash = assert(entry.sha256[arch])
        assert(#hash == 64 and hash:match("^%x+$"))
        local url = section.source:gsub("%${version}", version)
            :gsub("%${arch_alias}", assert(entry.arch_alias[arch]))
        print(platform .. " " .. arch .. " " .. version .. " " .. url)
    end
end
''',
        )
        rows = [line.split() for line in result.stdout.splitlines()]
        assert len(rows) == 6
        assert len({row[3] for row in rows}) == 6
        for platform, arch, version, url in rows:
            upstream_os = "darwin" if platform == "macosx" else platform
            upstream_arch = {"x86_64": "amd64", "aarch64": "arm64"}[arch]
            assert url == (
                f"https://github.com/kubescape/kubescape/releases/download/v{version}/"
                f"kubescape_{version}_{upstream_os}_{upstream_arch}.tar.gz"
            )


class TestIsolation:
    @pytest.mark.isolation
    def test_isolation_compliance(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)


class TestIndex:
    @pytest.mark.index
    def test_xim_add(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test(PKG, os.getenv("XLINGS_TEST_VERSION", "")), timeout=300)


class TestVerify:
    @pytest.mark.verify
    def test_registered_shim_and_offline_completion(self, tmp_path, monkeypatch):
        base = Path(xlings_home()) / "subos"
        selected = os.getenv("XLINGS_TEST_SUBOS")
        if not selected:
            selected = "current" if (base / "current" / ".xlings.json").is_file() else "default"
            monkeypatch.setenv("XLINGS_TEST_SUBOS", selected)
        shim = base / selected / "bin" / (PKG + (".exe" if os.name == "nt" else ""))
        assert shim.is_file(), "the package must provide a real xvm shim"
        assert_xvm_registered(PKG)
        env = dict(os.environ)
        env.pop("XLINGS_BIN", None)
        env.pop("XLINGS_SUBOS_LIB", None)
        env.update(HOME=str(tmp_path), USERPROFILE=str(tmp_path),
                   XDG_CONFIG_HOME=str(tmp_path / "config"),
                   XDG_CACHE_HOME=str(tmp_path / "cache"),
                   KUBECONFIG=str(tmp_path / "no-cluster-credentials"))
        result = subprocess.run(
            [str(shim), "completion", "bash"], check=True,
            capture_output=True, text=True, timeout=30, env=env,
        )
        assert "_kubescape" in result.stdout
        assert "complete" in result.stdout
        assert "scan" in result.stdout
        if os.name != "nt":
            subprocess.run(["bash", "-n"], input=result.stdout, text=True, check=True, timeout=10)
