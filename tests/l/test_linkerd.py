"""Linkerd edge CLI: package contracts and offline CRD rendering through xvm."""
import os
from pathlib import Path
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
    assert_platform_supported,
    assert_required_fields,
    assert_uses_new_api,
    assert_valid_spec,
    assert_valid_type,
    assert_valid_xvm_node_kinds,
    assert_xim_add_succeeds,
    assert_xvm_registered,
)
from tests.lib.platform_utils import project_root, under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "linkerd"
PKG_FILE = "pkgs/l/linkerd.lua"
RELEASE_VERSION = "edge-26.11.3"


def _version():
    return os.environ.get("XLINGS_TEST_VERSION", RELEASE_VERSION)


def _shim():
    suffix = ".exe" if os.name == "nt" else ""
    subos = os.environ.get("XLINGS_TEST_SUBOS")
    for name in ([subos] if subos else ["current", "default"]):
        candidate = Path(xlings_home()) / "subos" / name / "bin" / f"linkerd{suffix}"
        if candidate.is_file():
            return candidate
    pytest.fail("linkerd shim is missing from the isolated xlings home")


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_required_metadata(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert meta.spec == "2"
        assert_valid_type(meta)
        assert_no_typos(PKG_FILE)

    @pytest.mark.static
    def test_registered_program(self, meta):
        assert meta.programs == ["linkerd"]
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)

    @pytest.mark.static
    def test_platforms(self, meta):
        for platform in ("linux", "macosx", "windows"):
            assert_platform_supported(meta, platform)

    @pytest.mark.static
    def test_edge_channel_and_resource_matrix(self):
        lua = shutil.which("lua5.4") or shutil.which("lua")
        if not lua:
            pytest.skip("Lua interpreter unavailable")
        script = r'''
function import() end
assert(loadfile(arg[1]))()
assert(package.status == "dev", "edge must not be presented as stable")
assert(package.ci.mirror == true)
local expected = {
    linux = { "x86_64", "aarch64" },
    macosx = { "x86_64", "aarch64" },
    windows = { "x86_64" },
}
for platform, arches in pairs(expected) do
    local section = assert(package.xpm[platform])
    local version = assert(section.latest.ref)
    assert(version:match("^edge%-"), "channel-qualified upstream version required")
    local entry = assert(section[version])
    for _, arch in ipairs(arches) do
        local resource = entry[arch] or entry
        local sha = (type(resource.sha256) == "table") and resource.sha256[arch] or resource.sha256
        assert(type(sha) == "string" and #sha == 64 and sha:match("^[0-9a-f]+$"))
        local url = resource.url or section.source
        assert(url:match("^https://github%.com/linkerd/linkerd2/releases/download/"))
    end
    if platform == "windows" then
        assert(not entry.aarch64 and not (entry.sha256 and entry.sha256.aarch64),
               "upstream does not supply Windows arm64")
    end
end
'''
        result = subprocess.run(
            [lua, "-", PKG_FILE], input=script, text=True,
            capture_output=True, timeout=15, cwd=project_root(),
        )
        assert result.returncode == 0, result.stdout + result.stderr


class TestIsolation:
    @pytest.mark.isolation
    @pytest.mark.parametrize("check", [
        assert_no_exec_xvm,
        assert_no_bashrc_modification,
        assert_no_direct_path_modification,
        assert_uses_new_api,
        assert_no_direct_pkg_manager,
    ])
    def test_isolation(self, check):
        check(PKG_FILE)


class TestIndex:
    @pytest.mark.index
    def test_register(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test(PKG, _version()), timeout=300)


class TestVerify:
    @pytest.mark.verify
    def test_client_version(self):
        result = subprocess.run(
            [str(_shim()), "version", "--client"],
            capture_output=True, text=True, timeout=30,
        )
        assert result.returncode == 0, result.stdout + result.stderr
        assert _version() in result.stdout, result.stdout

    @pytest.mark.verify
    def test_registration(self, monkeypatch):
        shim = _shim()
        monkeypatch.setenv("XLINGS_TEST_SUBOS", shim.parent.parent.name)
        assert_xvm_registered("linkerd")

    @pytest.mark.verify
    def test_render_crds_without_cluster(self, tmp_path):
        env = os.environ.copy()
        env.update({
            "HOME": str(tmp_path),
            "USERPROFILE": str(tmp_path),
            "XDG_CONFIG_HOME": str(tmp_path / "config"),
            "XDG_CACHE_HOME": str(tmp_path / "cache"),
            "KUBECONFIG": str(tmp_path / "nonexistent-kubeconfig"),
        })
        result = subprocess.run(
            [str(_shim()), "install", "--crds", "--ignore-cluster"],
            capture_output=True, text=True, timeout=45, cwd=tmp_path, env=env,
        )
        assert result.returncode == 0, result.stderr
        assert "kind: CustomResourceDefinition" in result.stdout
        assert "name: serviceprofiles.linkerd.io" in result.stdout
        assert "group: linkerd.io" in result.stdout
        assert "kind: ServiceProfile" in result.stdout
        assert not (tmp_path / "nonexistent-kubeconfig").exists()
