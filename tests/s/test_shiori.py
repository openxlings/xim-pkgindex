"""Shiori resource contracts and an offline SQLite bookmark round trip."""
import json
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
    assert_uninstall_succeeds,
    assert_uses_new_api,
    assert_valid_spec,
    assert_valid_type,
    assert_valid_xvm_node_kinds,
    assert_xim_add_succeeds,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "shiori"
PKG_FILE = "pkgs/s/shiori.lua"
VERSION = "1.8.0"
ROOT = Path(__file__).resolve().parents[2]


@pytest.mark.static
def test_metadata():
    meta = parse_xpkg(PKG_FILE)
    assert_required_fields(meta)
    assert_valid_spec(meta)
    assert_valid_type(meta)
    assert_valid_xvm_node_kinds(meta)
    assert_config_registers_package_name(meta)
    assert_no_typos(PKG_FILE)


@pytest.mark.static
def test_resource_matrix_and_update_urls():
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter is unavailable")
    script = '''
import = function() end
dofile(arg[1])
assert(package.spec == "2")
assert(package.programs[1] == "shiori" and #package.programs == 1)
local auto = assert(package.extensions.autoupdate)
assert(auto.source == "https://github.com/go-shiori/shiori/releases")
assert(auto.resources.GLOBAL.required)
local expected = {
    linux = {x86_64 = true, aarch64 = true},
    macosx = {x86_64 = true, aarch64 = true},
    windows = {x86_64 = true},
}
local count = 0
for platform, arches in pairs(expected) do
    local matrix = assert(package.xpm[platform])
    local version = matrix.latest.ref
    local entry = assert(matrix[version])
    for arch in pairs(arches) do
        local hash = assert(entry.sha256[arch])
        assert(#hash == 64 and hash:match("^%x+$"))
        local runtime_url = matrix.source:gsub("%${arch}", arch):gsub("%${version}", version)
        local update_url = assert(auto.resources.GLOBAL.url[platform][arch])
            :gsub("%${tag}", "v" .. version):gsub("%${version}", version)
        assert(runtime_url == update_url, platform .. "/" .. arch)
        count = count + 1
    end
    for arch in pairs(entry.sha256) do assert(arches[arch]) end
end
assert(count == 5)
assert(package.xpm.windows[package.xpm.windows.latest.ref].sha256.aarch64 == nil)
'''
    subprocess.run(
        [lua, "-", PKG_FILE], input=script, text=True, capture_output=True,
        check=True, cwd=ROOT,
    )


@pytest.mark.isolation
def test_isolation():
    assert_no_exec_xvm(PKG_FILE)
    assert_no_bashrc_modification(PKG_FILE)
    assert_no_direct_path_modification(PKG_FILE)
    assert_uses_new_api(PKG_FILE)
    assert_no_direct_pkg_manager(PKG_FILE)


@pytest.mark.index
def test_index_registration():
    assert_xim_add_succeeds(PKG_FILE)


def _run(executable, *args):
    return subprocess.run(
        [str(executable), *map(str, args)], capture_output=True, text=True,
        check=True, timeout=20,
    ).stdout


@pytest.fixture(scope="module")
def installed_shiori():
    spec = under_test(PKG, VERSION)
    assert_install_succeeds(spec, timeout=180)
    home = Path(xlings_home())
    suffix = ".exe" if os.name == "nt" else ""
    shim = home / "subos" / "default" / "bin" / (PKG + suffix)
    try:
        assert shim.is_file(), f"Missing xvm route: {shim}"
        payloads = list((home / "data" / "xpkgs").glob(f"*-x-{PKG}/{VERSION}"))
        assert len(payloads) == 1
        for name in (PKG + suffix, "LICENSE", "README.md"):
            assert (payloads[0] / name).is_file(), f"Missing payload: {name}"
        yield shim
    finally:
        assert_uninstall_succeeds(spec)
        assert not shim.exists(), "Shiori shim survived uninstall"
        assert not any((home / "data" / "xpkgs").glob(f"*-x-{PKG}/{VERSION}"))


@pytest.mark.lifecycle
def test_payload_and_xvm_route(installed_shiori):
    result = subprocess.run(
        [str(installed_shiori), "version"], text=True, capture_output=True,
        check=True, timeout=20,
    )
    assert VERSION in result.stdout + result.stderr


@pytest.mark.verify
def test_offline_sqlite_bookmarks(installed_shiori, tmp_path):
    data = tmp_path / "data"
    common = ["--storage-directory", data]
    url = "https://example.invalid/xlings-offline"
    title = "Isolated offline bookmark"
    _run(installed_shiori, *common, "add", "--offline", "--no-archival",
         "--title", title, "--tags", "xlings", url)
    records = json.loads(_run(installed_shiori, *common, "print", "--json"))
    assert len(records) == 1
    assert records[0]["url"] == url
    assert records[0]["title"] == title
    assert records[0]["hasArchive"] is False
    assert records[0]["tags"][0]["name"] == "xlings"
    exported = tmp_path / "bookmarks.html"
    _run(installed_shiori, *common, "export", exported)
    assert url in exported.read_text(encoding="utf-8")
    assert title in exported.read_text(encoding="utf-8")
    _run(installed_shiori, *common, "delete", str(records[0]["id"]))
    assert url not in _run(installed_shiori, *common, "print", "--json")
