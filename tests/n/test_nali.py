"""Validate nali's resource matrix and offline annotation through its xvm shim."""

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
    assert_uses_new_api,
    assert_valid_spec,
    assert_valid_type,
    assert_valid_xvm_node_kinds,
    assert_xim_add_succeeds,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg


RECIPE = "pkgs/n/nali.lua"
ROOT = Path(__file__).resolve().parents[2]
VERSION = os.environ.get("XLINGS_TEST_VERSION", "0.8.1")
SUFFIX = ".exe" if os.name == "nt" else ""


@pytest.mark.static
def test_metadata():
    meta = parse_xpkg(RECIPE)
    assert_required_fields(meta)
    assert_valid_spec(meta)
    assert_valid_type(meta)
    assert_valid_xvm_node_kinds(meta)
    assert_config_registers_package_name(meta)
    assert_no_typos(RECIPE)
    assert meta.spec == "2" and meta.has_xvm_enable
    assert meta.programs == ["nali"]
    assert set(meta.platforms) == {"linux", "macosx", "windows"}
    assert meta.has_installed


@pytest.mark.static
def test_desktop_resources():
    """AArch64 Linux means upstream armv8, never the 32-bit ARM variants."""
    lua = shutil.which("lua5.4") or shutil.which("lua")
    assert lua, "Lua is required to validate the resolved resource matrix"
    script = r'''
import = function() end
dofile(arg[1])
local targets = {
    linux = {x86_64 = "linux-amd64", aarch64 = "linux-armv8"},
    macosx = {x86_64 = "darwin-amd64", aarch64 = "darwin-arm64"},
    windows = {x86_64 = "windows-amd64"},
}
for platform, archs in pairs(targets) do
    local versions = package.xpm[platform]
    local version = versions.latest.ref
    local resources = versions[version]
    for arch, upstream in pairs(archs) do
        local resource = resources[arch]
        local ext = platform == "windows" and ".zip" or ".gz"
        local expected = "https://github.com/zu1k/nali/releases/download/v"
            .. version .. "/nali-" .. upstream .. "-v" .. version .. ext
        assert(resource.url == expected, platform .. "/" .. arch)
        assert(#resource.sha256 == 64 and resource.sha256:match("^[0-9a-f]+$"))
    end
    for arch in pairs(resources) do
        assert(archs[arch], "unexpected architecture " .. platform .. "/" .. arch)
    end
end
'''
    subprocess.run([lua, "-", str(ROOT / RECIPE)], input=script, text=True,
                   check=True, timeout=15)


@pytest.mark.isolation
def test_hooks_stay_in_subos():
    assert_no_bashrc_modification(RECIPE)
    assert_no_direct_path_modification(RECIPE)
    assert_no_direct_pkg_manager(RECIPE)
    assert_no_exec_xvm(RECIPE)
    assert_uses_new_api(RECIPE)


@pytest.mark.index
def test_register():
    assert os.environ.get("XLINGS_HOME"), "use an isolated XLINGS_HOME"
    assert_xim_add_succeeds(RECIPE)
    overlay = Path(xlings_home()) / "data" / "xim-pkgindex-local"
    shutil.copytree(ROOT / "libs", overlay / "libs", dirs_exist_ok=True)


@pytest.mark.lifecycle
def test_install():
    assert os.environ.get("XLINGS_HOME"), "use an isolated XLINGS_HOME"
    assert_install_succeeds(under_test("nali", VERSION), timeout=240)


@pytest.fixture
def nali_command(tmp_path):
    """Keep upstream's configuration/data initialization out of the real home."""
    assert os.environ.get("XLINGS_HOME"), "use an isolated XLINGS_HOME"
    subos = Path(xlings_home()) / "subos"
    active = os.environ.get("XLINGS_TEST_SUBOS")
    if not active:
        active = "current" if (subos / "current" / "bin").is_dir() else "default"
    shim = subos / active / "bin" / ("nali" + SUFFIX)
    assert shim.is_file(), f"nali shim is missing: {shim}"
    home = tmp_path / "nali-home"
    home.mkdir()
    env = dict(os.environ, NALI_HOME=str(home), NO_COLOR="1",
               HTTP_PROXY="http://127.0.0.1:9", HTTPS_PROXY="http://127.0.0.1:9",
               ALL_PROXY="http://127.0.0.1:9", NO_PROXY="")
    return shim, env, home


@pytest.mark.verify
def test_version_and_completion(nali_command):
    shim, env, _ = nali_command
    version = subprocess.run([shim, "--version"], env=env, text=True,
                             capture_output=True, check=True, timeout=15)
    assert VERSION in version.stdout
    completion = subprocess.run([shim, "completion", "bash"], env=env, text=True,
                                capture_output=True, check=True, timeout=15)
    assert "__start_nali" in completion.stdout
    assert "complete" in completion.stdout


@pytest.mark.verify
def test_offline_cdn_annotation(nali_command):
    """Exercise actual domain lookup/JSON formatting with a local supported DB."""
    shim, env, home = nali_command
    (home / "cdn.yml").write_text(
        'example.test:\n  name: Fixture CDN\n  link: https://example.test\n',
        encoding="utf-8",
    )
    env["NALI_DB_CDN"] = "cdn"
    result = subprocess.run([shim, "--json", "edge.example.test"], env=env,
                            text=True, capture_output=True, check=True, timeout=15)
    annotation = json.loads(result.stdout)
    assert annotation["ip"] == "edge.example.test"
    assert annotation["source"] == "cdn"
    assert annotation["text"] == "Fixture CDN"
    assert annotation["info"] == {"name": "Fixture CDN", "link": "https://example.test"}
    assert not (home / "qqwry.dat").exists()
    assert not (home / "zxipv6wry.db").exists()
