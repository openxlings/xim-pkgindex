"""Argo CLI metadata, isolation, payload and offline workflow validation."""
import os
from pathlib import Path
import re
import shutil
import subprocess

import pytest

from tests.lib.assertions import (
    assert_config_registers_package_name, assert_no_bashrc_modification,
    assert_no_direct_path_modification, assert_no_direct_pkg_manager,
    assert_no_exec_xvm, assert_no_typos, assert_required_fields,
    assert_uses_new_api, assert_valid_spec, assert_valid_type,
    assert_valid_xvm_node_kinds, assert_xvm_registered,
)
from tests.lib.platform_utils import under_test, xlings_home, xpkgs_dir
from tests.lib.xpkg_parser import parse_xpkg

PKG = "argo"
PKG_FILE = "pkgs/a/argo.lua"
VERSION = "4.1.7"
REPO = Path(__file__).resolve().parents[2]
WORKFLOW = """apiVersion: argoproj.io/v1alpha1
kind: Workflow
metadata:
  generateName: offline-hello-
spec:
  entrypoint: hello
  templates:
    - name: hello
      container:
        image: alpine:3.22
        command: [echo]
        args: [hello]
"""


def _run_xlings(*args, timeout=180):
    command = shutil.which("xlings")
    assert command, "xlings is required"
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
            pytest.skip("Lua interpreter unavailable")
        subprocess.run(
            [lua, "-", PKG_FILE, VERSION],
            input='''
import = function() end
dofile(arg[1])
local version = arg[2]
local auto = package.extensions.autoupdate
assert(auto.source == package.repo .. "/releases")
assert(auto.resources.GLOBAL.required and not auto.resources.CN)
assert(package.archs[1] == "x86_64" and package.archs[2] == "aarch64")
for platform, arches in pairs({linux={"x86_64", "aarch64"}, macosx={"x86_64", "aarch64"}, windows={"x86_64"}}) do
    local p = assert(package.xpm[platform])
    assert(p.latest.ref == version)
    local v = assert(p[version])
    local count = 0
    for _ in pairs(v.sha256) do count = count + 1 end
    assert(count == #arches)
    for _, arch in ipairs(arches) do
        local hash = assert(v.sha256[arch])
        assert(#hash == 64 and hash:match("^%x+$"))
        local url = p.source:gsub("%${version}", version)
        if v.arch_alias then url = url:gsub("%${arch_alias}", v.arch_alias[arch]) end
        local update = assert(auto.resources.GLOBAL.url[platform][arch]):gsub("%${tag}", "v" .. version)
        assert(url == update, platform .. "/" .. arch)
    end
end
assert(not package.xpm.windows[version].sha256.aarch64)
''', text=True, capture_output=True, check=True, cwd=REPO, timeout=15,
        )


class TestIsolation:
    @pytest.mark.isolation
    def test_isolation(self, meta):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        imports = set(re.findall(r'import\("([^"]+)"\)', meta.raw_content))
        assert imports <= {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.xvm",
            "xim.pkgindex.payload", "xim.pkgindex.shell",
        }
        assert not re.search(
            r'\b(?:path\.|is_host\(|os\.(?:host|arch|curdir|execv)\(|raise\()',
            meta.raw_content,
        )


class TestIndex:
    @pytest.mark.index
    def test_registration(self):
        _run_xlings("config", "--add-xpkg", str(REPO / PKG_FILE), "--agent", timeout=45)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        output = _run_xlings("install", under_test(PKG), "--yes", "--agent")
        assert "installed" in output.lower(), output


class TestVerify:
    def _run(self, *args):
        root = Path(xlings_home()) / "subos"
        bindir = root / os.environ.get("XLINGS_TEST_SUBOS", "current") / "bin"
        if not bindir.is_dir():
            bindir = root / "default" / "bin"
        shim = bindir / ("argo.exe" if os.name == "nt" else "argo")
        assert shim.is_file(), f"Missing Argo shim: {shim}"
        return subprocess.run(
            [str(shim), *args], capture_output=True, text=True,
            encoding="utf-8", errors="replace", timeout=30,
        )

    @pytest.mark.verify
    def test_version(self):
        result = self._run("version", "--short")
        assert result.returncode == 0, result.stderr
        assert os.environ.get("XLINGS_TEST_VERSION", VERSION) in result.stdout

    @pytest.mark.verify
    def test_payload(self):
        version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        roots = list(Path(xpkgs_dir()).glob(f"*-x-argo/{version}"))
        exe = "argo.exe" if os.name == "nt" else "argo"
        assert any((root / exe).is_file() for root in roots), roots
        assert_xvm_registered(PKG)

    @pytest.mark.verify
    def test_offline_lint_accepts_and_rejects_workflows(self, tmp_path):
        manifest = tmp_path / "workflow.yaml"
        manifest.write_text(WORKFLOW, encoding="utf-8")
        result = self._run("lint", "--offline", "--no-color", str(manifest))
        assert result.returncode == 0, result.stdout + result.stderr
        assert "no linting errors" in (result.stdout + result.stderr).lower()
        manifest.write_text(WORKFLOW.replace("entrypoint: hello", "entrypoint: missing"), encoding="utf-8")
        result = self._run("lint", "--offline", "--no-color", str(manifest))
        assert result.returncode != 0, result.stdout + result.stderr
        assert "missing" in result.stdout + result.stderr
