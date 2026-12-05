"""goproxy's free GPL binary package contract and offline CLI checks."""
import json
import os
from pathlib import Path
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

PKG = "goproxy"
PKG_FILE = "pkgs/g/goproxy.lua"
VERSION = "15.3"
REPO = Path(__file__).resolve().parents[2]


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


def _xlings(*args):
    suffix = ".exe" if os.name == "nt" else ""
    binary = Path(xlings_home()) / "bin" / ("xlings" + suffix)
    command = str(binary) if binary.is_file() else shutil.which("xlings")
    assert command, "xlings is required for index and lifecycle tests"
    result = subprocess.run(
        [command, *args, "--agent"], capture_output=True, text=True,
        encoding="utf-8", errors="replace", timeout=180,
    )
    output = result.stdout + result.stderr
    assert result.returncode == 0 and "[error]" not in output.lower(), output
    return output


class TestStatic:
    @pytest.mark.static
    def test_metadata(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert meta.spec == "2"
        assert_valid_type(meta)
        assert_no_typos(PKG_FILE)
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)

    @pytest.mark.static
    def test_free_release_matrix(self):
        lua = shutil.which("lua5.4") or shutil.which("lua")
        if not lua:
            pytest.skip("Lua interpreter is unavailable")
        subprocess.run(
            [lua, "-", PKG_FILE],
            input=r'''
import = function() end
dofile(arg[1])
assert(package.licenses[1] == "GPL-3.0")
assert(package.ci.mirror == true)
local expected = {
  linux = { x86_64 = "00be86a17b16c4444fe86766e715c86a95d9e8e7bdf1b0b902ecd8bcf9cd8a54", aarch64 = "dd230006c13caee98d66233a2b5764ad8d3d58e6ea081cec61344ada8f55d015" },
  macosx = { x86_64 = "6c16a43752ad61dd3c7740f7a4a8a9113fbd3f661e44be4c17e744287a564d0e", aarch64 = "6f57ebf0c37dcbe950292b0afaa1903e2542e07096a75aebe748ea2c88f843bf" },
  windows = { x86_64 = "c3e064c6396d4e63f0d48fcd63fd44bd604b3a70aa22853ed7c21e3d48c1ca3f" },
}
for platform, archs in pairs(expected) do
  local p = assert(package.xpm[platform])
  assert(p.latest.ref == "15.3")
  local v = assert(p["15.3"])
  for arch, hash in pairs(archs) do
    assert(v.sha256[arch] == hash, platform .. "/" .. arch)
    assert(not tostring(p.source):find("commercial"))
  end
end
assert(package.xpm.windows["15.3"].sha256.aarch64 == nil)
assert(not tostring(package.extensions.autoupdate.resources.GLOBAL.url.linux.x86_64):find("commercial"))
''',
            cwd=REPO, text=True, capture_output=True, check=True, timeout=15,
        )


class TestIsolation:
    @pytest.mark.isolation
    def test_isolated_hooks(self, meta):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        assert set(meta.imports) <= {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.xvm", "xim.pkgindex.payload",
        }


def _shim_path(program="proxy"):
    subos = Path(xlings_home()) / "subos"
    name = os.environ.get("XLINGS_TEST_SUBOS", "current")
    root = subos / name
    if name == "current" and not root.is_dir():
        root = subos / "default"
    return root / "bin" / (program + (".exe" if os.name == "nt" else ""))


def _ensure_installed():
    if not _shim_path().is_file():
        _xlings("config", "--add-xpkg", str(REPO / PKG_FILE))
        _xlings("install", under_test(PKG), "--yes", "-u")

class TestIndex:
    @pytest.mark.index
    def test_register_and_search(self):
        _xlings("config", "--add-xpkg", str(REPO / PKG_FILE))
        assert PKG in _xlings("search", PKG)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        _xlings("config", "--add-xpkg", str(REPO / PKG_FILE))
        assert "installed" in _xlings("install", under_test(PKG), "--yes", "-u").lower()


class TestVerify:
    @pytest.mark.verify
    @pytest.mark.parametrize("program", ["proxy", "goproxy"])
    def test_version_and_help_are_offline(self, program):
        _ensure_installed()
        shim = _shim_path(program)
        assert shim.is_file(), f"Missing {program} xvm shim"
        env = os.environ.copy()
        env.pop("UPDATE_MIRROR", None)
        version = subprocess.run(
            [str(shim), "--version"], capture_output=True, text=True,
            encoding="utf-8", errors="replace", env=env, timeout=20,
        )
        assert version.returncode == 0, version.stderr
        assert VERSION in version.stdout or VERSION in version.stderr
        help_result = subprocess.run(
            [str(shim), "--help"], capture_output=True, text=True,
            encoding="utf-8", errors="replace", env=env, timeout=20,
        )
        assert help_result.returncode == 0, help_result.stderr
        assert "proxy" in help_result.stdout or "proxy" in help_result.stderr

    @pytest.mark.verify
    def test_payload_and_registration(self):
        _ensure_installed()
        exe = "proxy.exe" if os.name == "nt" else "proxy"
        roots = list(Path(xpkgs_dir()).glob(f"*-x-{PKG}/{VERSION}"))
        assert any((root / exe).is_file() for root in roots), roots
        registry = Path(xlings_home()) / "subos" / os.environ.get("XLINGS_TEST_SUBOS", "current") / ".xlings.json"
        if not registry.is_file():
            registry = Path(xlings_home()) / "subos" / "default" / ".xlings.json"
        workspace = json.loads(registry.read_text(encoding="utf-8"))["workspace"]
        assert {"proxy", "goproxy"} <= workspace.keys()

    @pytest.mark.verify
    def test_uninstall_removes_payload_and_shims(self):
        _ensure_installed()
        roots = list(Path(xpkgs_dir()).glob(f"*-x-{PKG}/{VERSION}"))
        assert roots, "Missing installed goproxy payload"
        _xlings("remove", under_test(PKG), "--yes")
        for program in ("proxy", "goproxy"):
            assert not _shim_path(program).exists()
        assert not any(root.exists() for root in roots)
        registry = _shim_path().parents[1] / ".xlings.json"
        workspace = json.loads(registry.read_text(encoding="utf-8"))["workspace"]
        assert not {"proxy", "goproxy"} & workspace.keys()
