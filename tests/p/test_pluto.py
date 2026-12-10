"""Pluto metadata, isolation, payload and offline Kubernetes API detection."""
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

PKG = "pluto"
PKG_FILE = "pkgs/p/pluto.lua"
VERSION = "5.24.6"
REPO = Path(__file__).resolve().parents[2]


def _run_xlings(*args, timeout=180):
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
    def test_metadata(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert meta.spec == "2"
        assert_valid_type(meta)
        assert_no_typos(PKG_FILE)
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)

    @pytest.mark.static
    def test_resource_matrix(self, meta):
        assert set(meta.platforms) == {"linux", "macosx", "windows"}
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
assert(auto.resources.GLOBAL.required == true)
assert(auto.resources.CN == nil)
assert(#package.archs == 2)
assert(package.archs[1] == "x86_64" and package.archs[2] == "aarch64")
for _, platform in ipairs({"linux", "macosx", "windows"}) do
    local p = assert(package.xpm[platform])
    assert(p.latest.ref == version)
    local v = assert(p[version])
    for _, arch in ipairs(package.archs) do
        local hash = assert(v.sha256[arch])
        assert(#hash == 64 and hash:match("^%x+$"))
        local url = p.source:gsub("%${version}", version)
            :gsub("%${arch_alias}", assert(v.arch_alias[arch]))
        local update = assert(auto.resources.GLOBAL.url[platform][arch])
            :gsub("%${tag}", "v" .. version):gsub("%${version}", version)
        assert(url == update, platform .. "/" .. arch .. " URL mismatch")
        assert(url:match("%.tar%.gz$"), "All upstream archives are tar.gz")
    end
end
''',
            text=True, capture_output=True, timeout=15,
        )
        assert result.returncode == 0, result.stdout + result.stderr


class TestIsolation:
    @pytest.mark.isolation
    def test_isolated_hooks(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)

    @pytest.mark.isolation
    def test_portable_runtime(self, meta):
        imports = set(re.findall(r'import\("([^\"]+)"\)', meta.raw_content))
        assert imports <= {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.xvm",
            "xim.pkgindex.payload", "xim.pkgindex.shell", "xim.pkgindex.winpath",
        }
        assert not re.search(
            r'\b(?:path\.|is_host\(|os\.(?:host|arch|curdir|execv)\(|raise\()',
            meta.raw_content,
        )


class TestIndex:
    @pytest.mark.index
    def test_register(self):
        _run_xlings("config", "--add-xpkg", str(REPO / PKG_FILE), "--agent", timeout=45)

    @pytest.mark.index
    def test_search(self):
        assert PKG in _run_xlings("search", PKG, "--agent", timeout=45)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        output = _run_xlings("install", under_test(PKG), "--yes", "--agent")
        assert "installed" in output.lower(), output


class TestVerify:
    def _run(self, *args, input=None):
        subos = Path(xlings_home()) / "subos"
        bindir = subos / os.environ.get("XLINGS_TEST_SUBOS", "current") / "bin"
        if not bindir.is_dir():
            bindir = subos / "default" / "bin"
        shim = bindir / ("pluto.exe" if os.name == "nt" else "pluto")
        assert shim.is_file(), f"Missing installed Pluto shim: {shim}"
        return subprocess.run(
            [str(shim), *args], input=input, capture_output=True, text=True,
            encoding="utf-8", errors="replace", timeout=30,
        )

    @pytest.mark.verify
    def test_version(self):
        result = self._run("version")
        assert result.returncode == 0, result.stdout + result.stderr
        assert os.environ.get("XLINGS_TEST_VERSION", VERSION) in result.stdout

    @pytest.mark.verify
    def test_payload(self):
        version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        roots = list(Path(xpkgs_dir()).glob(f"*-x-pluto/{version}"))
        exe = "pluto.exe" if os.name == "nt" else "pluto"
        assert any(all((root / name).is_file() for name in (exe, "LICENSE", "README.md"))
                   for root in roots), f"Pluto payload missing: {roots}"

    @pytest.mark.verify
    def test_xvm_registered(self):
        assert_xvm_registered(PKG)

    @pytest.mark.verify
    def test_offline_deprecated_manifest(self):
        manifest = """apiVersion: extensions/v1beta1
kind: Deployment
metadata:
  name: pluto-offline-smoke
spec:
  replicas: 1
  template:
    metadata:
      labels:
        app: smoke
    spec:
      containers:
        - name: smoke
          image: example.invalid/offline:1
"""
        result = self._run(
            "detect", "-o", "json", "--target-versions", "k8s=v1.22.0", "-",
            input=manifest,
        )
        assert result.returncode == 3, result.stdout + result.stderr
        rows = json.loads(result.stdout)["items"]
        assert len(rows) == 1
        row = rows[0]
        assert row["name"] == "pluto-offline-smoke"
        assert row["api"]["version"] == "extensions/v1beta1"
        assert row["api"]["kind"] == "Deployment"
        assert row["api"]["replacement-api"] == "apps/v1"
        assert row["deprecated"] is True and row["removed"] is True
        assert row["replacementAvailable"] is True

    @pytest.mark.verify
    def test_offline_current_manifest(self):
        result = self._run(
            "detect", "-o", "json", "--target-versions", "k8s=v1.22.0", "-",
            input="apiVersion: v1\nkind: ConfigMap\nmetadata:\n  name: current-api\n",
        )
        assert result.returncode == 0, result.stdout + result.stderr
        assert not json.loads(result.stdout).get("items")
