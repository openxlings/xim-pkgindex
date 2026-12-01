"""gau resource contracts and offline-only installed CLI checks."""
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
    assert_xim_add_succeeds,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG_FILE = "pkgs/g/gau.lua"
VERSION = "2.2.4"
ROOT = Path(__file__).resolve().parents[2]


@pytest.mark.static
def test_metadata_and_official_resource_matrix():
    meta = parse_xpkg(PKG_FILE)
    for check in (assert_required_fields, assert_valid_spec, assert_valid_type,
                  assert_valid_xvm_node_kinds, assert_config_registers_package_name):
        check(meta)
    assert_no_typos(PKG_FILE)
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua is required for resource-table evaluation")
    subprocess.run([lua, "-", str(ROOT / PKG_FILE)], input=r'''
import = function() end
dofile(arg[1])
assert(package.spec == "2" and package.name == "gau")
assert(package.licenses[1] == "MIT" and package.programs[1] == "gau")
assert(package.xvm_enable and #package.archs == 2)
assert(package.archs[1] == "x86_64" and package.archs[2] == "aarch64")
local expected = {
    linux = {"linux", "tar.gz", {
        x86_64="10e2e248c37cafb0be3f6d2931125296b95cd4186066d596d47fa417237529a9",
        aarch64="c194992df360d3a24e021c6dc5a5a0576cfd769be1d19cccb29adc1d3759637d",
    }},
    macosx = {"darwin", "tar.gz", {
        x86_64="03431aaa60e3efcd75235fcfa00f410088dfbf9fcc1eacdf39fa5a585090ee39",
        aarch64="228b149beaa115f4bccff872bb85c01b7a2a740a01a4cdfb5a2c28950f806ab1",
    }},
    windows = {"windows", "zip", {
        x86_64="46eac6d96c9479368d3006191611a33084f177fe4025efed985f40f4b7e51e64",
    }},
}
local count = 0
for platform, target in pairs(expected) do
    local section = assert(package.xpm[platform])
    assert(section.latest.ref == "2.2.4")
    assert(section.source == "https://github.com/lc/gau/releases/download/v${version}/gau_${version}_"
        .. target[1] .. "_${arch_alias}." .. target[2])
    local version = section[section.latest.ref]
    for arch, hash in pairs(version.sha256) do
        assert(target[3][arch] == hash)
        assert(version.arch_alias[arch] == ({x86_64="amd64", aarch64="arm64"})[arch])
        count = count + 1
    end
    for arch in pairs(target[3]) do assert(version.sha256[arch]) end
end
assert(count == 5)
''', text=True, capture_output=True, check=True, timeout=15)


@pytest.mark.isolation
@pytest.mark.parametrize("check", [
    assert_no_exec_xvm, assert_no_bashrc_modification,
    assert_no_direct_path_modification, assert_no_direct_pkg_manager,
    assert_uses_new_api,
])
def test_isolation(check):
    check(PKG_FILE)


@pytest.mark.isolation
def test_supported_hook_apis():
    content = (ROOT / PKG_FILE).read_text()
    assert set(re.findall(r'import\("([^"]+)"\)', content)) <= {
        "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.xvm",
        "xim.pkgindex.payload", "xim.pkgindex.shell",
    }
    assert not re.search(r"\b(?:path\.|is_host\(|os\.(?:host|arch|exists|curdir)\(|raise\()", content)


@pytest.mark.index
def test_register():
    assert_xim_add_succeeds(PKG_FILE)


def _xlings():
    suffix = ".exe" if os.name == "nt" else ""
    candidate = Path(xlings_home()) / "bin" / ("xlings" + suffix)
    executable = str(candidate) if candidate.is_file() else shutil.which("xlings" + suffix)
    assert executable, "xlings executable is missing"
    return executable


@pytest.mark.lifecycle
def test_install():
    env = os.environ.copy()
    subos = Path(xlings_home()) / "subos" / os.environ.get("XLINGS_TEST_SUBOS", "default")
    env["XLINGS_BIN"] = str(subos / "bin")
    env["XLINGS_SUBOS_LIB"] = str(subos / "lib")
    result = subprocess.run([_xlings(), "install", under_test("gau"), "-y"],
                            capture_output=True, text=True, timeout=180, env=env)
    assert result.returncode == 0, result.stdout + result.stderr
    assert _shim().is_file()


def _shim():
    subos = Path(xlings_home()) / "subos"
    for name in dict.fromkeys((os.environ.get("XLINGS_TEST_SUBOS", "current"), "default")):
        shim = subos / name / "bin" / ("gau.exe" if os.name == "nt" else "gau")
        if shim.is_file():
            return shim
    pytest.fail(f"Missing installed gau shim under {subos}")


@pytest.mark.verify
@pytest.mark.parametrize("flag,expected", [
    ("--version", "gau version: " + os.environ.get("XLINGS_TEST_VERSION", VERSION)),
    ("--help", "--providers"),
])
def test_offline_cli(flag, expected):
    result = subprocess.run([str(_shim()), flag], capture_output=True,
                            text=True, check=True, timeout=15, stdin=subprocess.DEVNULL)
    assert expected in result.stdout + result.stderr
