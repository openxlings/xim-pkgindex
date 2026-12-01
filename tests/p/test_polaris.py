"""Polaris CLI: upstream resource matrix and offline Kubernetes manifest audits."""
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
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG_FILE = "pkgs/p/polaris.lua"
VERSION = "10.2.7"
ROOT = Path(__file__).resolve().parents[2]


def _xlings(*args):
    name = "xlings.exe" if os.name == "nt" else "xlings"
    candidate = Path(xlings_home()) / "bin" / name
    executable = str(candidate) if candidate.is_file() else shutil.which(name)
    assert executable, "native xlings executable missing"
    env = os.environ.copy()
    subos = os.environ.get("XLINGS_TEST_SUBOS", "default")
    env["XLINGS_BIN"] = str(Path(xlings_home()) / "subos" / subos / "bin")
    env["XLINGS_SUBOS_LIB"] = str(Path(xlings_home()) / "subos" / subos / "lib")
    result = subprocess.run([executable, *args], capture_output=True, text=True,
                            timeout=180, env=env)
    assert result.returncode == 0, result.stdout + result.stderr
    return result


@pytest.mark.static
def test_metadata():
    meta = parse_xpkg(PKG_FILE)
    for check in (assert_required_fields, assert_valid_spec, assert_valid_type,
                  assert_valid_xvm_node_kinds, assert_config_registers_package_name):
        check(meta)
    assert_no_typos(PKG_FILE)
    assert meta.name == "polaris" and meta.spec == "2"
    assert meta.programs == ["polaris"]
    assert meta.has_installed and meta.has_install and meta.has_uninstall


@pytest.mark.static
def test_official_matrix_and_autoupdate():
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter unavailable for resource table assertions")
    script = r'''
import = function() end
dofile(arg[1])
assert(package.licenses[1] == "Apache-2.0" and package.xvm_enable)
assert(#package.archs == 2 and package.ci.mirror)
local auto = package.extensions.autoupdate
assert(auto.source == "https://github.com/FairwindsOps/polaris/releases")
assert(not auto.resources.CN)
local count = 0
for platform, osname in pairs({linux="linux", macosx="darwin", windows="windows"}) do
    local section = package.xpm[platform]
    assert(section.latest.ref == "10.2.7")
    local entry = section[section.latest.ref]
    local expected = { x86_64="amd64", aarch64="arm64" }
    if platform == "windows" then
        expected.aarch64 = nil
        assert(not entry.sha256.aarch64)
        assert(not auto.resources.GLOBAL.url.windows.aarch64)
    end
    for arch, alias in pairs(expected) do
        assert(entry.arch_alias[arch] == alias)
        local hash = assert(entry.sha256[arch])
        assert(#hash == 64 and not hash:find("[^0-9a-f]"))
        local base = "https://github.com/FairwindsOps/polaris/releases/download/"
        assert(section.source == base .. "v${version}/polaris_${version}_" .. osname .. "_${arch_alias}.tar.gz")
        assert(auto.resources.GLOBAL.url[platform][arch] == base .. "${tag}/polaris_${version}_" .. osname .. "_" .. alias .. ".tar.gz")
        count = count + 1
    end
end
assert(count == 5)
'''
    subprocess.run([lua, "-", str(ROOT / PKG_FILE)], input=script, text=True,
                   capture_output=True, timeout=10, check=True)


@pytest.mark.isolation
@pytest.mark.parametrize("check", [
    assert_no_exec_xvm, assert_no_bashrc_modification,
    assert_no_direct_path_modification, assert_uses_new_api,
    assert_no_direct_pkg_manager,
])
def test_subos_isolation(check):
    check(PKG_FILE)


@pytest.mark.isolation
def test_supported_hooks_and_payload():
    src = (ROOT / PKG_FILE).read_text()
    assert set(re.findall(r'import\("([^"]+)"\)', src)) == {
        "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.xvm", "xim.pkgindex.payload",
    }
    assert not re.search(r"\b(?:path\.|is_host\(|os\.(?:host|arch|exists|curdir)\(|raise\()", src)
    assert 'os.mv(source, dir .. "/" .. file)' in src
    assert "payload.present(required_files())" in src
    assert "payload.require(required_files())" in src
    # Installing the CLI must not contact a cluster or deploy a server.
    assert "system.exec" not in src and "os.exec" not in src


@pytest.mark.index
def test_registration():
    _xlings("config", "--add-xpkg", str(ROOT / PKG_FILE))


@pytest.mark.lifecycle
def test_install():
    _xlings("install", under_test("polaris", os.environ.get("XLINGS_TEST_VERSION", VERSION)), "-y")


@pytest.fixture
def polaris(tmp_path):
    home = Path(xlings_home())
    base = home / "subos"
    subos = os.environ.get("XLINGS_TEST_SUBOS") or (
        "current" if (base / "current" / "bin").is_dir() else "default"
    )
    name = "polaris.exe" if os.name == "nt" else "polaris"
    shim = base / subos / "bin" / name
    namespace = "local" if under_test("polaris").startswith("local:") else "xim"
    payload = home / "data" / "xpkgs" / f"{namespace}-x-polaris" / os.environ.get("XLINGS_TEST_VERSION", VERSION) / name
    assert shim.is_file(), f"missing Polaris xvm shim: {shim}"
    assert payload.is_file(), f"missing Polaris executable: {payload}"
    env = os.environ.copy()
    env.update(HOME=str(tmp_path), USERPROFILE=str(tmp_path),
               XDG_CONFIG_HOME=str(tmp_path / "config"), XDG_CACHE_HOME=str(tmp_path / "cache"),
               KUBECONFIG=str(tmp_path / "no-kubeconfig"), XLINGS_HOME=str(home),
               XLINGS_BIN=str(shim.parent), XLINGS_SUBOS_LIB=str(base / subos / "lib"))

    def run(*args):
        return subprocess.run([str(shim), *args], cwd=tmp_path, env=env,
                              capture_output=True, text=True, timeout=20)

    return run


@pytest.mark.verify
def test_version(polaris):
    result = polaris("version")
    assert result.returncode == 0, result.stdout + result.stderr
    assert os.environ.get("XLINGS_TEST_VERSION", VERSION) in result.stdout


@pytest.mark.verify
@pytest.mark.parametrize("privileged,flag,status,score", [
    (True, "--set-exit-code-on-danger", 3, 0),
    (True, "--set-exit-code-below-score=100", 4, 0),
    (False, "--set-exit-code-on-danger", 0, 100),
])
def test_offline_manifest_audit(polaris, tmp_path, privileged, flag, status, score):
    # No kubeconfig, cluster, Helm, image pull or output URL: audit only this file.
    manifest = tmp_path / "deployment.yaml"
    manifest.write_text("""apiVersion: apps/v1
kind: Deployment
metadata:
  name: polaris-offline
  namespace: default
spec:
  replicas: 1
  selector:
    matchLabels:
      app: polaris-offline
  template:
    metadata:
      labels:
        app: polaris-offline
    spec:
      containers:
        - name: app
          image: example.invalid/offline:1
          securityContext:
            privileged: """ + str(privileged).lower() + "\n")
    # Documented audit exits: danger=3, score below threshold=4, clean=0.
    result = polaris("audit", "--audit-path", str(manifest), "--format", "json",
                     "--checks", "runAsPrivileged", flag)
    assert result.returncode == status, result.stdout + result.stderr
    audit = json.loads(result.stdout)
    assert audit["Score"] == score
    resources = [r for r in audit["Results"] if r["Name"] == "polaris-offline"]
    assert len(resources) == 1 and resources[0]["Kind"] == "Deployment"
    containers = resources[0]["PodResult"]["ContainerResults"]
    finding = next(c for c in containers if c["Name"] == "app")["Results"]["runAsPrivileged"]
    assert finding["Success"] is (not privileged)
    assert finding["Severity"] == "danger"
    assert finding["Message"]
