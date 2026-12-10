"""Tests for the DevPod CLI package."""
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
    assert_platform_supported,
    assert_required_fields,
    assert_uses_new_api,
    assert_valid_spec,
    assert_valid_type,
    assert_valid_xvm_node_kinds,
    assert_xim_add_succeeds,
)
from tests.lib.platform_utils import skip_if_not, under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "devpod"
PKG_FILE = "pkgs/d/devpod.lua"
RELEASE_VERSION = "0.6.15"
REPO_ROOT = Path(__file__).resolve().parents[2]


def _run_lua(script):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter not available")
    proc = subprocess.run([lua, "-e", script, PKG_FILE], cwd=REPO_ROOT, capture_output=True, text=True)
    assert proc.returncode == 0, proc.stderr


def _devpod_bin():
    roots = list((Path(xlings_home()) / "data" / "xpkgs").glob(f"*-x-{PKG}/{RELEASE_VERSION}/devpod"))
    assert len(roots) == 1, f"expected one installed DevPod CLI payload, got {roots}"
    return str(roots[0])
@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_required_metadata(self, meta):
        assert_required_fields(meta)
        assert meta.spec == "2"
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert meta.programs == ["devpod"]
        for platform in ("linux", "macosx", "windows"):
            assert_platform_supported(meta, platform)

    @pytest.mark.static
    def test_resources_cover_only_published_cli_assets(self):
        _run_lua(r'''
function import() end
assert(loadfile("pkgs/d/devpod.lua"))()
local x = package
assert(x.name == "devpod")
assert(x.xpm.linux["latest"].ref == "0.6.15")
assert(x.xpm.macosx["latest"].ref == "0.6.15")
assert(x.xpm.windows["latest"].ref == "0.6.15")
local expected = {
  linux = { x86_64 = "cc50bce09229d5a6d448ac1d4494327f4b8f7a20321e5fcee3bfec1aef0d20c5", aarch64 = "9226161e0c9f5a45d0f8d1778f940498e787b650f0e0fcf3c29f1f67e7a3f272" },
  macosx = { x86_64 = "1205fc8626d9daa011479ded3ce7271359714f0d011acfcf739adf90901a6ee8", aarch64 = "0c50934f4199732ff37e89708bc5c028ecda75d854a151cb2644e4ba39f4d7f7" },
  windows = { x86_64 = "1143199442d6340136b0f826e6d371df87dcd9392ea33cb68d4a12e04e1aebcd" }
}
for os_name, arches in pairs(expected) do
  local entry = x.xpm[os_name]["0.6.15"]
  assert(entry and entry.sha256)
  for arch, digest in pairs(arches) do assert(entry.sha256[arch] == digest) end
  for arch in pairs(entry.sha256) do assert(arches[arch]) end
end
assert(not x.xpm.windows["0.6.15"].sha256.aarch64)
assert(x.extensions.autoupdate.resources.GLOBAL.required)
''')

    @pytest.mark.static
    def test_package_registration_and_isolation_contract(self, meta):
        assert_no_typos(PKG_FILE)
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        src = (REPO_ROOT / PKG_FILE).read_text(encoding="utf-8")
        assert not re.search(r'\b(?:path\.|is_host\(|os\.host\(|raise\()', src)


class TestIndex:
    @pytest.mark.index
    def test_xim_add(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestIsolation:
    @pytest.mark.isolation
    def test_uses_supported_imports(self):
        src = (REPO_ROOT / PKG_FILE).read_text(encoding="utf-8")
        imports = set(re.findall(r'import\("([^"]+)"\)', src))
        assert imports <= {"xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.system", "xim.libxpkg.xvm"}


class TestLifecycle:
    @pytest.mark.lifecycle
    @skip_if_not("linux")
    def test_install(self):
        assert_install_succeeds(under_test(PKG, RELEASE_VERSION), timeout=300)


class TestVerify:
    @pytest.mark.verify
    @skip_if_not("linux")
    def test_cli_version(self):
        exe = _devpod_bin()
        proc = subprocess.run([str(exe), "version"], capture_output=True, text=True, timeout=20)
        assert proc.returncode == 0, proc.stderr
        assert RELEASE_VERSION in proc.stdout + proc.stderr

    @pytest.mark.verify
    @skip_if_not("linux")
    def test_offline_workspace_list(self, tmp_path, monkeypatch):
        exe = _devpod_bin()
        monkeypatch.setenv("DEVPOD_HOME", str(tmp_path / "isolated-devpod-home"))
        proc = subprocess.run([str(exe), "list"], capture_output=True, text=True, timeout=20)
        assert proc.returncode == 0, proc.stdout + proc.stderr
        assert "NAME" in proc.stdout and "PROVIDER" in proc.stdout
        assert not list((tmp_path / "isolated-devpod-home").glob("**/ssh_config"))
