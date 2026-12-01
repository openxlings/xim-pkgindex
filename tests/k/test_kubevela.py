"""KubeVela CLI: isolated installation and offline definition rendering."""
import json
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
    assert_xvm_registered,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "kubevela"
PKG_FILE = "pkgs/k/kubevela.lua"
VERSION = "1.11.2"
ROOT = Path(__file__).resolve().parents[2]


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


@pytest.mark.static
class TestStatic:
    def test_metadata(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_no_typos(PKG_FILE)
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)
        assert meta.name == PKG

    def test_resource_matrix(self):
        lua = shutil.which("lua5.4") or shutil.which("lua")
        if not lua:
            pytest.skip("Lua interpreter unavailable")
        script = r'''
import = function() end
dofile(arg[1])
assert(package.spec == "2")
assert(#package.programs == 1 and package.programs[1] == "vela")
assert(package.repo == "https://github.com/kubevela/kubevela")
assert(#package.archs == 2)
local upstream = {linux = "linux", macosx = "darwin", windows = "windows"}
local alias = {x86_64 = "amd64", aarch64 = "arm64"}
for platform, osname in pairs(upstream) do
    local versions = package.xpm[platform]
    assert(versions.latest.ref == "1.11.2")
    local entry = versions["1.11.2"]
    for arch, archname in pairs(alias) do
        assert(entry.arch_alias[arch] == archname)
        local hash = entry.sha256[arch]
        assert(#hash == 64 and hash:match("^[0-9a-f]+$"))
        local ext = platform == "windows" and "zip" or "tar.gz"
        local expected = "https://github.com/kubevela/kubevela/releases/download/v1.11.2/vela-v1.11.2-" .. osname .. "-" .. archname .. "." .. ext
        local source = versions.source:gsub("%${version}", "1.11.2"):gsub("%${arch_alias}", archname)
        local update = package.extensions.autoupdate.resources.GLOBAL.url[platform][arch]:gsub("%${tag}", "v1.11.2")
        assert(source == expected and update == expected)
    end
end
assert(package.extensions.autoupdate.resources.CN == nil)
'''
        subprocess.run(
            [lua, "-", PKG_FILE], input=script, text=True, cwd=ROOT,
            capture_output=True, check=True, timeout=10,
        )

    def test_payload_and_registration_contract(self):
        source = (ROOT / PKG_FILE).read_text(encoding="utf-8")
        assert "payload.unpack" in source and "strip = 1" in source
        assert 'payload.require' in source and 'payload.present' in source
        assert 'xvm.add("vela"' in source
        assert 'xvm.remove("vela")' in source
        assert 'xvm.add("kubevela"' not in source
        assert "kubectl-vela" not in source.split("package =", 1)[1]


@pytest.mark.isolation
class TestIsolation:
    def test_policy(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        source = (ROOT / PKG_FILE).read_text(encoding="utf-8")
        imports = re.findall(r'import\("([^"]+)"\)', source)
        assert all(name.startswith("xim.libxpkg.") or name == "xim.pkgindex.payload" for name in imports)
        assert not re.search(r'\b(?:path\.|os\.(?:host|arch|curdir|exists|execv)\(|raise\(|try\s*\{)', source)
        assert not re.search(r'\b(?:system|os)\.exec\s*\(', source)


@pytest.mark.index
class TestIndex:
    def test_register(self):
        assert_xim_add_succeeds(PKG_FILE)


@pytest.mark.lifecycle
class TestLifecycle:
    def test_install(self):
        assert_install_succeeds(under_test(PKG, VERSION))


@pytest.mark.verify
class TestVerify:
    @staticmethod
    def run(tmp_path, *args):
        env = dict(os.environ)
        env.update({
            "HOME": str(tmp_path), "USERPROFILE": str(tmp_path),
            "XDG_CONFIG_HOME": str(tmp_path / "config"),
            "XDG_CACHE_HOME": str(tmp_path / "cache"),
            "KUBECONFIG": str(tmp_path / "absent-kubeconfig"),
            "IGNORE_KUBE_CONFIG": "true",
        })
        result = subprocess.run(
            ["vela", *args], cwd=tmp_path, env=env,
            capture_output=True, text=True, timeout=15,
        )
        assert result.returncode == 0, result.stdout + result.stderr
        return result.stdout + result.stderr

    def test_version(self, tmp_path):
        assert VERSION in self.run(tmp_path, "version")

    def test_offline_definition_roundtrip(self, tmp_path):
        fixture = tmp_path / "configmap.yaml"
        fixture.write_text(
            "apiVersion: v1\nkind: ConfigMap\nmetadata:\n  name: offline-demo\n"
            "data:\n  message: hello-from-vela\n", encoding="utf-8",
        )
        cue = tmp_path / "offline-demo.cue"
        output = tmp_path / "definition.yaml"
        self.run(tmp_path, "def", "init", "offline-demo", "-t", "component",
                 "--template-yaml", str(fixture), "-o", str(cue))
        assert cue.is_file()
        self.run(tmp_path, "def", "render", str(cue), "-o", str(output))
        rendered = output.read_text(encoding="utf-8")
        assert "kind: ComponentDefinition" in rendered
        assert "name: offline-demo" in rendered
        assert "hello-from-vela" in rendered
        assert not (tmp_path / "absent-kubeconfig").exists()

    def test_xvm_registration(self):
        assert_xvm_registered("vela")
        subos = os.environ.get("XLINGS_TEST_SUBOS", "current")
        registry = Path(xlings_home()) / "subos" / subos / ".xlings.json"
        workspace = json.loads(registry.read_text(encoding="utf-8"))["workspace"]
        assert "vela" in workspace
        assert "kubevela" not in workspace
