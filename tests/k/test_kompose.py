"""Kompose resource coverage, isolation and offline Kubernetes conversion."""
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

PKG = "kompose"
PKG_FILE = "pkgs/k/kompose.lua"
VERSION = "1.39.0"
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
    def test_complete_native_resource_matrix(self, meta):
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
local matrix = {
    linux = {"x86_64", "aarch64"},
    macosx = {"x86_64", "aarch64"},
    windows = {"x86_64"},
}
for platform, archs in pairs(matrix) do
    local p = assert(package.xpm[platform])
    assert(p.latest.ref == version)
    local v = assert(p[version])
    local count = 0
    for _ in pairs(v.sha256) do count = count + 1 end
    assert(count == #archs)
    for _, arch in ipairs(archs) do
        local hash = assert(v.sha256[arch])
        assert(#hash == 64 and hash:match("^%x+$"))
        local url = p.source:gsub("%${version}", version)
        if v.arch_alias then
            url = url:gsub("%${arch_alias}", v.arch_alias[arch])
        end
        local update = assert(auto.resources.GLOBAL.url[platform][arch])
            :gsub("%${tag}", "v" .. version)
        assert(url == update, platform .. "/" .. arch)
    end
end
''', text=True, capture_output=True, timeout=15,
        )
        assert result.returncode == 0, result.stdout + result.stderr


class TestIsolation:
    @pytest.mark.isolation
    def test_subos_policy(self, meta):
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
    def test_register_and_search(self):
        _run_xlings("config", "--add-xpkg", str(REPO / PKG_FILE), "--agent", timeout=45)
        assert PKG in _run_xlings("search", PKG, "--agent")


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        output = _run_xlings("install", under_test(PKG, version), "-y", "--agent")
        assert "installed" in output.lower(), output


class TestVerify:
    def _run(self, *args):
        subos = Path(xlings_home()) / "subos"
        bindir = subos / os.environ.get("XLINGS_TEST_SUBOS", "current") / "bin"
        if not bindir.is_dir():
            bindir = subos / "default" / "bin"
        shim = bindir / ("kompose.exe" if os.name == "nt" else "kompose")
        assert shim.is_file(), f"Missing kompose shim: {shim}"
        result = subprocess.run(
            [str(shim), *args], capture_output=True, text=True,
            encoding="utf-8", errors="replace", timeout=30,
        )
        assert result.returncode == 0, result.stdout + result.stderr
        return result.stdout

    @pytest.mark.verify
    def test_version_and_payload(self):
        version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        assert version in self._run("version")
        exe = "kompose.exe" if os.name == "nt" else "kompose"
        roots = list(Path(xpkgs_dir()).glob(f"*-x-kompose/{version}"))
        assert any((root / exe).is_file() for root in roots), roots
        assert_xvm_registered(PKG)

    @pytest.mark.verify
    def test_offline_compose_conversion(self, tmp_path):
        compose = tmp_path / "compose.yaml"
        compose.write_text(
            'services:\n  web:\n    image: nginx:1.27-alpine\n'
            '    ports:\n      - "8080:80"\n', encoding="utf-8",
        )
        resources = tmp_path / "resources"
        resources.mkdir()
        self._run("convert", "-f", str(compose), "--out", str(resources), "--json")
        assert {path.name for path in resources.iterdir()} == {
            "web-service.json", "web-deployment.json",
        }
        service = json.loads((resources / "web-service.json").read_text(encoding="utf-8"))
        deployment = json.loads((resources / "web-deployment.json").read_text(encoding="utf-8"))
        assert service["metadata"]["name"] == "web"
        assert service["spec"]["ports"][0]["port"] == 8080
        assert service["spec"]["ports"][0]["targetPort"] == 80
        container = deployment["spec"]["template"]["spec"]["containers"][0]
        assert container["image"] == "nginx:1.27-alpine"
        assert container["ports"][0]["containerPort"] == 80
