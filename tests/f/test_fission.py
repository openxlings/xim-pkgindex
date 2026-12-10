"""Fission CLI contracts and local-only declarative specification smoke."""
import os
from pathlib import Path
import re
import shutil
import subprocess

import pytest
import yaml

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
from tests.lib.platform_utils import project_root, under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "fission"
PKG_FILE = "pkgs/f/fission.lua"
VERSION = "1.27.0"


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_metadata(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)
        assert_no_typos(PKG_FILE)
        assert meta.programs == [PKG]
        assert set(meta.platforms) == {"linux", "macosx", "windows"}

    @pytest.mark.static
    def test_official_cli_matrix(self):
        lua = shutil.which("lua") or shutil.which("lua5.4")
        if not lua:
            pytest.skip("Lua interpreter not available")
        script = r'''
import = function() end
dofile(arg[1])
local platforms = {linux = "linux", macosx = "darwin", windows = "windows"}
local aliases = {x86_64 = "amd64", aarch64 = "arm64"}
for platform, upstream in pairs(platforms) do
    local versions = assert(package.xpm[platform])
    local version = versions.latest.ref
    local entry = assert(versions[version])
    local count = 0
    for arch, hash in pairs(entry.sha256) do
        count = count + 1
        assert(aliases[arch] and entry.arch_alias[arch] == aliases[arch])
        assert(#hash == 64 and hash:match("^%x+$"))
        assert(platform ~= "windows" or arch == "x86_64")
        local filename = "fission-v" .. version .. "-" .. upstream .. "-" .. aliases[arch]
            .. (platform == "windows" and ".exe" or "")
        local expected = "https://github.com/fission/fission/releases/download/v" .. version .. "/" .. filename
        local resolved = versions.source:gsub("%${version}", version)
            :gsub("%${arch_alias}", aliases[arch])
        assert(resolved == expected, resolved)
        local template = package.extensions.autoupdate.resources.GLOBAL.url[platform][arch]
        assert(template:gsub("%${tag}", "v" .. version) == expected)
    end
    assert(count == (platform == "windows" and 1 or 2))
end
'''
        result = subprocess.run(
            [lua, "-", str(Path(project_root()) / PKG_FILE)],
            input=script, capture_output=True, text=True, timeout=15,
        )
        assert result.returncode == 0, result.stdout + result.stderr


class TestIsolation:
    @pytest.mark.isolation
    def test_subos_contract(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        content = (Path(project_root()) / PKG_FILE).read_text(encoding="utf-8")
        imports = re.findall(r'import\("([^\"]+)"\)', content)
        assert all(name.startswith(("xim.libxpkg.", "xim.pkgindex.")) for name in imports)
        assert not re.search(r"\bpath\.|os\.host\(|\braise\(|\btry\s*\{", content)


class TestIndex:
    @pytest.mark.index
    def test_register(self):
        assert_xim_add_succeeds(PKG_FILE)


@pytest.fixture(scope="module")
def installed_cli():
    version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
    spec = under_test(PKG, version)
    assert_install_succeeds(spec, timeout=300)
    namespace = spec.split(":", 1)[0]
    exe = "fission.exe" if os.name == "nt" else "fission"
    payload = Path(xlings_home()) / "data" / "xpkgs" / f"{namespace}-x-fission" / version / exe
    assert payload.is_file(), f"Missing CLI payload: {payload}"
    subos = os.environ.get("XLINGS_TEST_SUBOS", "current")
    shim = Path(xlings_home()) / "subos" / subos / "bin" / exe
    assert shim.is_file(), f"Missing CLI shim: {shim}"
    return shim


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self, installed_cli):
        assert installed_cli.is_file()


class TestVerify:
    @pytest.mark.verify
    def test_registration(self, installed_cli):
        assert_xvm_registered(PKG)

    @pytest.mark.verify
    def test_local_spec(self, installed_cli, tmp_path):
        # Fission requires a syntactically valid context even for local commands.
        # Never read the user's kubeconfig or target a real Kubernetes endpoint.
        kubeconfig = tmp_path / "kubeconfig"
        kubeconfig.write_text(
            "apiVersion: v1\nkind: Config\n"
            "clusters:\n- name: offline\n  cluster:\n    server: https://127.0.0.1:1\n"
            "contexts:\n- name: offline\n  context:\n    cluster: offline\n    user: offline\n"
            "current-context: offline\nusers:\n- name: offline\n  user: {}\n",
            encoding="utf-8",
        )
        env = {**os.environ, "HOME": str(tmp_path), "USERPROFILE": str(tmp_path),
               "KUBECONFIG": str(kubeconfig)}
        specdir = tmp_path / "specs"
        result = subprocess.run(
            [str(installed_cli), "spec", "init", "--name", "xlings-smoke",
             "--deployid", "xlings-smoke", "--specdir", str(specdir)],
            env=env, cwd=tmp_path, capture_output=True, text=True, timeout=20,
        )
        assert result.returncode == 0, result.stdout + result.stderr
        config = yaml.safe_load((specdir / "fission-deployment-config.yaml").read_text(encoding="utf-8"))
        assert config == {"apiVersion": "fission.io/v1", "kind": "DeploymentConfig",
                          "name": "xlings-smoke", "uid": "xlings-smoke"}
        assert (specdir / "README").is_file()
