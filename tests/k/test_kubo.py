"""Kubo package contract and an entirely offline IPFS add/cat round trip."""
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

PKG = "kubo"
VERSION = "0.43.2"
PKG_FILE = "pkgs/k/kubo.lua"
ROOT = Path(__file__).resolve().parents[2]


@pytest.mark.static
def test_metadata_and_official_resources():
    meta = parse_xpkg(PKG_FILE)
    for check in (assert_required_fields, assert_valid_spec, assert_valid_type,
                  assert_valid_xvm_node_kinds, assert_config_registers_package_name):
        check(meta)
    assert_no_typos(PKG_FILE)
    assert meta.spec == "2" and meta.programs == ["ipfs"]
    assert set(meta.platforms) == {"linux", "macosx", "windows"}
    lua = shutil.which("lua5.4") or shutil.which("lua")
    assert lua, "Lua is required to validate the resource matrix"
    subprocess.run([lua, "-", str(ROOT / PKG_FILE)], input=r'''
import = function() end
dofile(arg[1])
assert(package.licenses[1] == "MIT" and package.licenses[2] == "Apache-2.0")
assert(package.xvm_enable and #package.archs == 2)
local hashes = {
    linux = {"94b3199660350530438be8bebf51e1e995d0bfae57184294c2f35b9a128378ca", "5a9115f2d2ce64c60c3a9d0743c3e47d723bcd9b0fff76af730eab0b49c0be62"},
    macosx = {"134fd3c2923936ff0b725986a86123d7d735fc6847cfc0f9a14881207f03a169", "62a0d2cdfdc831bb9e21b89d8d6c7cd1f3187ab42efc8a359482e7d9be75679a"},
    windows = {"cca66dedb6bd80d5d6c7ca6b08e574f3a9c74a0f7057f8ddf18f2bb7b073f59f", "7607e6f884fe4d4a4e2ebf8c76b58ca8ddb9c3b1cb84dddc29a799f7b99c4266"},
}
for platform, upstream in pairs({linux="linux", macosx="darwin", windows="windows"}) do
    local section = assert(package.xpm[platform])
    assert(section.latest.ref == "0.43.2")
    local entry = assert(section[section.latest.ref])
    for i, arch in ipairs({"x86_64", "aarch64"}) do
        local alias = i == 1 and "amd64" or "arm64"
        assert(entry.arch_alias[arch] == alias)
        assert(entry.sha256[arch] == hashes[platform][i])
        local url = section.source:gsub("%${version}", "0.43.2"):gsub("%${arch_alias}", alias)
        local ext = platform == "windows" and ".zip" or ".tar.gz"
        assert(url == "https://github.com/ipfs/kubo/releases/download/v0.43.2/kubo_v0.43.2_" .. upstream .. "-" .. alias .. ext)
    end
end
assert(package.xpm.linux.deps.runtime[1] == "xim:glibc@>=2.39")
''', text=True, capture_output=True, check=True, timeout=10)


@pytest.mark.isolation
@pytest.mark.parametrize("check", [
    assert_no_exec_xvm, assert_no_bashrc_modification,
    assert_no_direct_path_modification, assert_no_direct_pkg_manager,
    assert_uses_new_api,
])
def test_isolation(check):
    check(PKG_FILE)


@pytest.mark.isolation
def test_portable_api_and_no_daemon_start():
    source = (ROOT / PKG_FILE).read_text()
    assert not re.search(r"\b(?:path\.|os\.host\(|is_host\(|raise\()", source)
    imports = re.findall(r'import\("([^"]+)"\)', source)
    assert all(name.startswith("xim.libxpkg.") or name == "xim.pkgindex.payload" for name in imports)
    assert not re.search(r"(?:system|os)\.exec\([^\n]*(?:daemon|install\.sh|/usr/local)", source)


def _bindir():
    root = Path(xlings_home()) / "subos"
    selected = os.environ.get("XLINGS_TEST_SUBOS")
    return root / (selected or ("current" if (root / "current").is_dir() else "default")) / "bin"


def _xlings(*args):
    candidate = Path(xlings_home()) / "bin" / ("xlings.exe" if os.name == "nt" else "xlings")
    executable = str(candidate) if candidate.is_file() else shutil.which("xlings")
    assert executable, "xlings is unavailable"
    env = dict(os.environ, XLINGS_HOME=xlings_home(), XLINGS_BIN=str(_bindir()),
               XLINGS_SUBOS_LIB=str(_bindir().parent / "lib"))
    result = subprocess.run([executable, *args], env=env, stdin=subprocess.DEVNULL,
                            capture_output=True, text=True, timeout=300)
    assert result.returncode == 0, result.stdout + result.stderr
    return result.stdout + result.stderr


def _shim():
    executable = _bindir() / ("ipfs.exe" if os.name == "nt" else "ipfs")
    assert executable.is_file(), f"Missing xvm ipfs shim: {executable}"
    return str(executable)


@pytest.mark.index
def test_register_and_search():
    _xlings("config", "--add-xpkg", str(ROOT / PKG_FILE))
    assert PKG in _xlings("search", PKG)


@pytest.mark.lifecycle
def test_install():
    _xlings("install", under_test(PKG, os.environ.get("XLINGS_TEST_VERSION", VERSION)), "-y")
    _shim()


def _ipfs(tmp_path, *args):
    env = dict(os.environ, IPFS_PATH=str(tmp_path / "ipfs-repo"), IPFS_UPDATE_CHECK="0")
    for key in ("HOME", "USERPROFILE", "XDG_CONFIG_HOME", "APPDATA", "LOCALAPPDATA"):
        env[key] = str(tmp_path)
    result = subprocess.run([_shim(), "--offline", *args], cwd=tmp_path, env=env,
                            stdin=subprocess.DEVNULL, capture_output=True, timeout=30)
    assert result.returncode == 0, result.stdout.decode(errors="replace") + result.stderr.decode(errors="replace")
    return result.stdout


@pytest.mark.verify
def test_version(tmp_path):
    assert os.environ.get("XLINGS_TEST_VERSION", VERSION).encode() in _ipfs(tmp_path, "version")


@pytest.mark.verify
def test_offline_add_cat(tmp_path):
    _ipfs(tmp_path, "init", "--empty-repo", "--profile=test")
    content = b"Kubo offline content-addressed storage proof.\n\x00\xff"
    path = tmp_path / "proof.bin"
    path.write_bytes(content)
    cid = _ipfs(tmp_path, "add", "--quiet", "--pin=false", str(path)).decode().strip()
    assert re.fullmatch(r"Qm[1-9A-HJ-NP-Za-km-z]{44}", cid), cid
    assert _ipfs(tmp_path, "cat", cid) == content
    assert not (tmp_path / "ipfs-repo" / "api").exists(), "No daemon should have started"


@pytest.mark.lifecycle
def test_remove_last():
    _xlings("remove", under_test(PKG), "-y")
    assert not (_bindir() / ("ipfs.exe" if os.name == "nt" else "ipfs")).exists()
