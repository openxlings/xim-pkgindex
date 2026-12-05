"""Loki server-only resources, SubOS isolation, and offline binary checks."""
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
    assert_required_fields,
    assert_uses_new_api,
    assert_valid_spec,
    assert_valid_type,
    assert_valid_xvm_node_kinds,
    assert_xim_add_succeeds,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG_FILE = "pkgs/l/loki.lua"
ROOT = Path(__file__).resolve().parents[2]
VERSION = "3.7.11"


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


@pytest.mark.static
def test_metadata(meta):
    for check in (assert_required_fields, assert_valid_spec, assert_valid_type,
                  assert_valid_xvm_node_kinds, assert_config_registers_package_name):
        check(meta)
    assert_no_typos(PKG_FILE)
    assert meta.name == "loki" and meta.spec == "2"
    assert meta.programs == ["loki"]
    assert meta.has_xvm_enable
    assert meta.has_installed and meta.has_install and meta.has_config and meta.has_uninstall
    assert set(meta.platforms) == {"linux", "macosx", "windows"}


@pytest.mark.static
def test_server_resource_matrix():
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter unavailable for resource table assertions")
    # Evaluate only the declarative metadata, not hooks or mocked runtime APIs.
    script = r'''
local f = assert(io.open(arg[1], "r"))
local source = f:read("*a")
f:close()
assert(load(assert(source:match("^(.-)\nimport%("))))()
assert(package.repo == "https://github.com/grafana/loki")
assert(package.licenses[1] == "AGPL-3.0")
assert(#package.archs == 2 and package.archs[1] == "x86_64" and package.archs[2] == "aarch64")
local base = "https://github.com/grafana/loki/releases/download/v${version}/loki-"
for platform, upstream in pairs({linux="linux", macosx="darwin", windows="windows"}) do
    local section = assert(package.xpm[platform])
    local suffix = platform == "windows" and ".exe.zip" or ".zip"
    assert(section.source == base .. upstream .. "-${arch_alias}" .. suffix)
    local release = assert(section[section.latest.ref])
    local arches = { x86_64="amd64", aarch64="arm64" }
    if platform == "windows" then
        arches.aarch64 = nil
        assert(not release.sha256.aarch64 and not release.arch_alias.aarch64)
    end
    for arch, alias in pairs(arches) do
        assert(release.arch_alias[arch] == alias)
        local hash = assert(release.sha256[arch])
        assert(#hash == 64 and not hash:find("[^0-9a-f]"))
    end
    for arch in pairs(release.sha256) do assert(arches[arch]) end
end
'''
    result = subprocess.run([lua, "-", str(ROOT / PKG_FILE)], input=script,
                            capture_output=True, text=True, timeout=10)
    assert result.returncode == 0, result.stdout + result.stderr


@pytest.mark.isolation
@pytest.mark.parametrize("check", [
    assert_no_exec_xvm,
    assert_no_bashrc_modification,
    assert_no_direct_path_modification,
    assert_no_direct_pkg_manager,
    assert_uses_new_api,
])
def test_subos_isolation(check):
    check(PKG_FILE)


@pytest.mark.isolation
def test_supported_imports(meta):
    assert set(meta.imports) == {
        "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.xvm",
        "xim.pkgindex.payload", "xim.pkgindex.shell",
    }


@pytest.mark.index
def test_registration():
    assert_xim_add_succeeds(PKG_FILE)


@pytest.mark.lifecycle
def test_install():
    assert_install_succeeds(under_test("loki", os.environ.get("XLINGS_TEST_VERSION", VERSION)))


@pytest.mark.verify
def test_offline_version(tmp_path):
    home = Path(xlings_home())
    name = "loki.exe" if os.name == "nt" else "loki"
    base = home / "subos"
    subos = os.environ.get("XLINGS_TEST_SUBOS") or (
        "current" if (base / "current" / "bin").is_dir() else "default"
    )
    namespace = "local" if under_test("loki").startswith("local:") else "xim"
    version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
    payload = home / "data" / "xpkgs" / f"{namespace}-x-loki" / version / name
    shim = base / subos / "bin" / name
    assert payload.is_file(), f"missing normalized server executable: {payload}"
    assert shim.is_file(), f"missing Loki route: {shim}"
    assert not list(payload.parent.glob("loki-*")), "platform-suffixed binary was not normalized"
    env = os.environ.copy()
    env.update(HOME=str(tmp_path), USERPROFILE=str(tmp_path))
    # The version flag exits without reading a config or starting a listener.
    for executable in (payload, shim):
        result = subprocess.run([str(executable), "--version"], capture_output=True,
                                text=True, timeout=15, env=env, cwd=tmp_path)
        assert result.returncode == 0, result.stdout + result.stderr
        assert f"loki, version {version}" in result.stdout + result.stderr
    assert not list(tmp_path.iterdir()), "offline version check created server state"
