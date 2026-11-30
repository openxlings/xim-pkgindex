"""Velero CLI metadata, isolation, native payload and offline CRD generation."""
import json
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
    assert_xvm_registered,
)
from tests.lib.platform_utils import under_test, xlings_home, xpkgs_dir
from tests.lib.xpkg_parser import parse_xpkg

PKG = "velero"
PKG_FILE = "pkgs/v/velero.lua"
VERSION = "1.19.0"
REPO = Path(__file__).resolve().parents[2]


def _run_xlings(*args, timeout=180):
    """Use the native client without login-shell environment overrides or WSL."""
    suffix = ".exe" if os.name == "nt" else ""
    binary = Path(xlings_home()) / "bin" / ("xlings" + suffix)
    command = str(binary) if binary.is_file() else shutil.which("xlings")
    assert command, "xlings is required for index and lifecycle checks"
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
    def test_required_fields(self, meta):
        assert_required_fields(meta)

    @pytest.mark.static
    def test_valid_spec(self, meta):
        assert_valid_spec(meta)
        assert meta.spec == "2"

    @pytest.mark.static
    def test_valid_type(self, meta):
        assert_valid_type(meta)

    @pytest.mark.static
    def test_no_typos(self):
        assert_no_typos(PKG_FILE)

    @pytest.mark.static
    def test_config_registers_package_name(self, meta):
        assert_config_registers_package_name(meta)

    @pytest.mark.static
    def test_valid_xvm_node_kinds(self, meta):
        assert_valid_xvm_node_kinds(meta)

    @pytest.mark.static
    def test_complete_resource_matrix(self, meta):
        assert set(meta.platforms) == {"linux", "macosx", "windows"}
        lua = shutil.which("lua5.4") or shutil.which("lua")
        assert lua, "Lua is required to validate resource selection"
        result = subprocess.run(
            [lua, "-", str(REPO / PKG_FILE), VERSION],
            input='''
import = function() end
dofile(arg[1])
local version = arg[2]
local auto = assert(package.extensions.autoupdate)
assert(auto.source == package.repo .. "/releases")
assert(auto.resources.GLOBAL.required == true)
assert(auto.resources.CN == nil)
assert(package.archs[1] == "x86_64" and package.archs[2] == "aarch64")
assert(package.xvm_enable and package.programs[1] == package.name)
local matrix = {
    linux = {"x86_64", "aarch64"},
    macosx = {"x86_64", "aarch64"},
    windows = {"x86_64"},
}
for platform, archs in pairs(matrix) do
    local p = assert(package.xpm[platform])
    assert(p.latest.ref == version and p.deps == nil)
    local v = assert(p[version])
    local count = 0
    for _ in pairs(v.sha256) do count = count + 1 end
    assert(count == #archs)
    for _, arch in ipairs(archs) do
        local hash = assert(v.sha256[arch])
        assert(#hash == 64 and hash:match("^%x+$"))
        local url = p.source:gsub("%${version}", version)
            :gsub("%${arch_alias}", v.arch_alias[arch])
        local update = assert(auto.resources.GLOBAL.url[platform][arch])
            :gsub("%${tag}", "v" .. version)
        assert(url == update, platform .. "/" .. arch .. " URL mismatch")
    end
end
assert(package.xpm.windows[version].sha256.aarch64 == nil)
assert(auto.resources.GLOBAL.url.windows.aarch64 == nil)
''',
            text=True, capture_output=True, cwd=REPO, timeout=15,
        )
        assert result.returncode == 0, result.stdout + result.stderr


class TestIsolation:
    @pytest.mark.isolation
    def test_no_exec_xvm(self):
        assert_no_exec_xvm(PKG_FILE)

    @pytest.mark.isolation
    def test_no_bashrc(self):
        assert_no_bashrc_modification(PKG_FILE)

    @pytest.mark.isolation
    def test_no_path_modification(self):
        assert_no_direct_path_modification(PKG_FILE)

    @pytest.mark.isolation
    def test_new_api(self):
        assert_uses_new_api(PKG_FILE)

    @pytest.mark.isolation
    def test_no_host_package_manager(self):
        assert_no_direct_pkg_manager(PKG_FILE)

    @pytest.mark.isolation
    def test_portable_runtime(self, meta):
        imports = set(re.findall(r'import\("([^"]+)"\)', meta.raw_content))
        assert imports <= {
            "xim.libxpkg.pkginfo", "xim.libxpkg.xvm", "xim.pkgindex.payload",
        }
        assert not re.search(
            r'\b(?:path\.|is_host\(|os\.(?:host|arch|curdir|execv)\(|raise\()',
            meta.raw_content,
        )


class TestIndex:
    @pytest.mark.index
    def test_xim_add(self):
        _run_xlings("config", "--add-xpkg", str(REPO / PKG_FILE), "--agent", timeout=45)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        output = _run_xlings("install", under_test(PKG), "--yes", "--agent")
        assert "installed" in output.lower(), output


class TestVerify:
    def _run(self, *args, env=None):
        home = Path(xlings_home()) / "subos"
        subos = os.environ.get("XLINGS_TEST_SUBOS", "current")
        bindir = home / subos / "bin"
        if not bindir.is_dir():
            bindir = home / "default" / "bin"
        shim = bindir / ("velero.exe" if os.name == "nt" else "velero")
        assert shim.is_file(), f"Missing installed Velero shim: {shim}"
        return subprocess.run(
            [str(shim), *args], capture_output=True, text=True,
            encoding="utf-8", check=True, timeout=30, env=env,
        ).stdout

    @pytest.mark.verify
    def test_client_version(self):
        expected = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        output = self._run("version", "--client-only")
        assert f"Version: v{expected}" in output
        assert "Server:" not in output

    @pytest.mark.verify
    def test_payload(self):
        version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        roots = list(Path(xpkgs_dir()).glob(f"*-x-velero/{version}"))
        exe = "velero.exe" if os.name == "nt" else "velero"
        assert any((root / exe).is_file() and (root / "LICENSE").is_file()
                   for root in roots), f"Velero executable/license missing: {roots}"

    @pytest.mark.verify
    def test_xvm_registered(self):
        assert_xvm_registered(PKG)

    @pytest.mark.verify
    def test_generate_crds_offline(self, tmp_path):
        # No credentials, cluster, provider, or network is needed: --dry-run
        # prints the embedded CRDs without installing any Kubernetes resources.
        env = os.environ.copy()
        env["KUBECONFIG"] = str(tmp_path / "absent-kubeconfig")
        result = json.loads(self._run(
            "install", "--crds-only", "--dry-run", "-o", "json", env=env,
        ))
        assert result["kind"] == "List"
        definitions = result["items"]
        assert definitions
        assert all(item["kind"] == "CustomResourceDefinition" for item in definitions)
        names = {item["metadata"]["name"] for item in definitions}
        assert {"backups.velero.io", "restores.velero.io", "schedules.velero.io"} <= names
        for item in definitions:
            assert item["spec"]["group"] == "velero.io"
            assert any(v.get("served") and v.get("storage") for v in item["spec"]["versions"])
