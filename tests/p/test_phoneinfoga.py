"""Official PhoneInfoga binaries; verification never scans a phone number."""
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

PKG_FILE = "pkgs/p/phoneinfoga.lua"
VERSION = "2.11.0"
ROOT = Path(__file__).resolve().parents[2]


@pytest.mark.static
def test_metadata():
    meta = parse_xpkg(PKG_FILE)
    for check in (assert_required_fields, assert_valid_spec, assert_valid_type,
                  assert_valid_xvm_node_kinds, assert_config_registers_package_name):
        check(meta)
    assert_no_typos(PKG_FILE)
    assert meta.name == "phoneinfoga" and meta.spec == "2"
    assert meta.programs == ["phoneinfoga"]
    assert meta.has_installed and meta.has_install and meta.has_uninstall


@pytest.mark.static
def test_official_resource_matrix():
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter unavailable for resource table assertions")
    script = r'''
import = function() end
dofile(arg[1])
assert(package.licenses[1] == "GPL-3.0" and package.xvm_enable)
assert(#package.archs == 2)
local auto = package.extensions.autoupdate
local base = "https://github.com/sundowndev/phoneinfoga/releases"
assert(auto.source == base and not auto.resources.CN)
local count = 0
for platform, osname in pairs({linux="Linux", macosx="Darwin", windows="Windows"}) do
    local section = package.xpm[platform]
    local entry = section[section.latest.ref]
    assert(section.latest.ref == "2.11.0")
    assert(section.source == base .. "/download/v${version}/phoneinfoga_" .. osname .. "_${arch_alias}.tar.gz")
    for arch, alias in pairs({x86_64="x86_64", aarch64="arm64"}) do
        assert(entry.arch_alias[arch] == alias)
        local hash = assert(entry.sha256[arch])
        assert(#hash == 64 and not hash:find("[^0-9a-f]"))
        assert(auto.resources.GLOBAL.url[platform][arch] == base .. "/download/${tag}/phoneinfoga_" .. osname .. "_" .. alias .. ".tar.gz")
        count = count + 1
    end
end
assert(count == 6)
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
def test_supported_hook_apis():
    source = (ROOT / PKG_FILE).read_text()
    imports = re.findall(r'import\("([^"]+)"\)', source)
    assert all(name.startswith("xim.libxpkg.") or name == "xim.pkgindex.payload"
               for name in imports)
    assert not re.search(r"\b(?:path\.|is_host\(|os\.(?:host|arch|exists|curdir)\(|raise\()", source)


def _xlings(*args):
    name = "xlings.exe" if os.name == "nt" else "xlings"
    candidate = Path(xlings_home()) / "bin" / name
    executable = str(candidate) if candidate.is_file() else shutil.which(name)
    assert executable, "native xlings executable missing"
    env = os.environ.copy()
    subos = os.environ.get("XLINGS_TEST_SUBOS", "default")
    env.update(XLINGS_HOME=xlings_home(),
               XLINGS_BIN=str(Path(xlings_home()) / "subos" / subos / "bin"),
               XLINGS_SUBOS_LIB=str(Path(xlings_home()) / "subos" / subos / "lib"))
    result = subprocess.run([executable, *args], capture_output=True, text=True,
                            timeout=180, env=env)
    assert result.returncode == 0, result.stdout + result.stderr
    return result


@pytest.mark.index
def test_registration():
    _xlings("config", "--add-xpkg", str(ROOT / PKG_FILE))


@pytest.mark.lifecycle
def test_install():
    _xlings("install", under_test("phoneinfoga", os.environ.get("XLINGS_TEST_VERSION", VERSION)), "-y")


@pytest.fixture
def phoneinfoga_paths():
    home = Path(xlings_home())
    name = "phoneinfoga.exe" if os.name == "nt" else "phoneinfoga"
    base = home / "subos"
    subos = os.environ.get("XLINGS_TEST_SUBOS") or (
        "current" if (base / "current" / "bin").is_dir() else "default"
    )
    namespace = "local" if under_test("phoneinfoga").startswith("local:") else "xim"
    version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
    shim = base / subos / "bin" / name
    payload = home / "data" / "xpkgs" / f"{namespace}-x-phoneinfoga" / version / name
    assert shim.is_file(), f"missing PhoneInfoga shim: {shim}"
    assert payload.is_file(), f"missing PhoneInfoga payload: {payload}"
    return shim, payload


@pytest.mark.verify
@pytest.mark.parametrize("args,expected", [
    (["version"], "PhoneInfoga"),
    (["--help"], "Available Commands:"),
    (["scan", "--help"], "The phone number to scan (E164 or international format)"),
])
def test_offline_help_and_version(phoneinfoga_paths, tmp_path, args, expected):
    # Help/version return before scanner initialization. No phone numbers, API
    # tokens, external services, listeners, or user configuration are involved.
    env = os.environ.copy()
    env.update(HOME=str(tmp_path), USERPROFILE=str(tmp_path))
    for executable in phoneinfoga_paths:
        result = subprocess.run([str(executable), *args], capture_output=True,
                                text=True, timeout=10, cwd=tmp_path, env=env)
        output = result.stdout + result.stderr
        assert result.returncode == 0, output
        assert expected in output
        if args == ["version"]:
            assert os.environ.get("XLINGS_TEST_VERSION", VERSION) in output
