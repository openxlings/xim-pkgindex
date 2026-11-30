"""Tests for the Alist file-list and WebDAV server package."""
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
from tests.lib.xpkg_parser import parse_xpkg


ROOT = Path(__file__).resolve().parents[2]
PKG_FILE = "pkgs/a/alist.lua"
VERSION = "3.66.0"
SHA256 = {
    "x86_64": "dfdd7be485963261b1edf445361977e626f23cb2ace12281fe50a0070fa22149",
    "aarch64": "2a562a2d0b4349d4999574ee77bd71ffdac37de70b94c227a1582b02e0d916b3",
}


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


@pytest.mark.index
def test_index_registration():
    assert_xim_add_succeeds(PKG_FILE)


@pytest.fixture(scope="module")
def run_lua():
    lua = shutil.which("lua5.4") or shutil.which("lua")
    assert lua, "Lua is required to evaluate the Alist recipe"

    def run(source):
        result = subprocess.run(
            [lua, "-", PKG_FILE], input=source, text=True,
            capture_output=True, cwd=ROOT, timeout=10,
        )
        assert result.returncode == 0, result.stdout + result.stderr
        return result.stdout

    return run


@pytest.mark.static
def test_metadata(meta):
    assert_required_fields(meta)
    assert_valid_spec(meta)
    assert_valid_type(meta)
    assert_no_typos(PKG_FILE)
    assert_config_registers_package_name(meta)
    assert meta.name == "alist"
    assert meta.spec == "2"
    assert meta.pkg_type == "package"
    assert meta.programs == ["alist"]
    assert meta.platforms == {"linux": True}
    assert meta.has_xvm_enable
    assert meta.has_installed and meta.has_install
    assert meta.has_config and meta.has_uninstall
    for field in ("homepage", "repo", "docs", "licenses", "status", "categories", "keywords"):
        assert re.search(rf"\b{field}\s*=", meta.raw_content), field


@pytest.mark.static
def test_verified_resources_and_updater(run_lua):
    output = run_lua(r'''
function import() end
assert(loadfile(arg[1]))()
local version = assert(package.xpm.linux.latest.ref)
assert(version == "3.66.0")
local linux = package.xpm.linux
local entry = assert(linux[version])
local expected = {
    x86_64 = {
        alias = "amd64",
        sha256 = "dfdd7be485963261b1edf445361977e626f23cb2ace12281fe50a0070fa22149",
    },
    aarch64 = {
        alias = "arm64",
        sha256 = "2a562a2d0b4349d4999574ee77bd71ffdac37de70b94c227a1582b02e0d916b3",
    },
}
assert(#package.archs == 2)
for _, arch in ipairs(package.archs) do
    local selected = assert(expected[arch], "unsupported architecture")
    assert(entry.arch_alias[arch] == selected.alias)
    local digest = assert(entry.sha256[arch])
    assert(digest == selected.sha256 and #digest == 64)
    local url = package.xpm.source:gsub("%${version}", version)
        :gsub("%${arch_alias}", selected.alias)
    local expected_url = "https://github.com/AlistGo/alist/releases/download/v" .. version
        .. "/alist-linux-musl-" .. selected.alias .. ".tar.gz"
    assert(url == expected_url)
    local update = package.extensions.autoupdate.resources.GLOBAL.url.linux[arch]
    assert(update:gsub("%${tag}", "v" .. version) == expected_url)
    print(arch .. "\t" .. version .. "\t" .. url .. "\t" .. digest)
end
for arch in pairs(entry.sha256) do assert(expected[arch], "undeclared architecture") end
for platform in pairs(package.xpm) do
    assert(platform == "source" or platform == "linux", "unverified platform")
end
''')
    rows = [line.split("\t") for line in output.splitlines()]
    assert len(rows) == len(SHA256)
    for arch, version, url, digest in rows:
        assert arch in SHA256
        assert version == VERSION
        assert url == (
            f"https://github.com/AlistGo/alist/releases/download/v{VERSION}/"
            f"alist-linux-musl-{ {'x86_64': 'amd64', 'aarch64': 'arm64'}[arch] }.tar.gz"
        )
        assert re.fullmatch(r"[0-9a-f]{64}", digest)
        assert digest == SHA256[arch]


@pytest.mark.static
def test_flat_archive_install_and_xvm_hooks(meta):
    source = meta.raw_content
    assert 'local dir = pkginfo.install_dir()' in source
    assert 'assert(os.isfile("alist")' in source
    assert 'os.mv("alist", dir .. "/alist")' in source
    assert 'assert(os.isfile(dir .. "/alist")' in source
    assert 'xvm.add("alist", { bindir = dir })' in source
    assert 'xvm.remove("alist")' in source
    assert_valid_xvm_node_kinds(meta)


@pytest.mark.isolation
def test_subos_isolation():
    assert_no_exec_xvm(PKG_FILE)
    assert_no_bashrc_modification(PKG_FILE)
    assert_no_direct_path_modification(PKG_FILE)
    assert_no_direct_pkg_manager(PKG_FILE)
    assert_uses_new_api(PKG_FILE)
