"""Coder CLI metadata, isolation, registration, and offline consumer behavior."""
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
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xlings_client import XlingsClient
from tests.lib.xpkg_parser import parse_xpkg
from tests.lib.xvm_client import XvmClient

PKG = "coder"
PKG_FILE = "pkgs/c/coder.lua"
VERSION = "2.38.11"
ROOT = Path(__file__).resolve().parents[2]


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


@pytest.mark.static
def test_metadata(meta):
    assert_required_fields(meta)
    assert_valid_spec(meta)
    assert_valid_type(meta)
    assert_no_typos(PKG_FILE)
    assert_config_registers_package_name(meta)
    assert_valid_xvm_node_kinds(meta)
    assert meta.spec == "2"
    assert meta.programs == [PKG]
    assert set(meta.platforms) == {"linux", "macosx", "windows"}


@pytest.mark.static
def test_resource_matrix_and_updater_agree():
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter unavailable")
    result = subprocess.run(
        [lua, "-", PKG_FILE, VERSION], cwd=ROOT, text=True, capture_output=True,
        timeout=10, input='''
import = function() end
dofile(arg[1])
local version = arg[2]
local upstream = {linux = "linux", macosx = "darwin", windows = "windows"}
local arches = {x86_64 = "amd64", aarch64 = "arm64"}
assert(#package.archs == 2)
for platform, upstream_os in pairs(upstream) do
    local matrix = package.xpm[platform]
    assert(matrix.latest.ref == version)
    local entry = matrix[version]
    for arch, alias in pairs(arches) do
        assert(entry.arch_alias[arch] == alias)
        assert(#entry.sha256[arch] == 64 and entry.sha256[arch]:match("^%x+$"))
        local resolved = matrix.source:gsub("%${version}", version):gsub("%${arch_alias}", alias)
        local update = package.extensions.autoupdate.resources.GLOBAL.url[platform][arch]
            :gsub("%${tag}", "v" .. version):gsub("%${version}", version)
        assert(resolved == update)
        local extension = platform == "linux" and "tar.gz" or "zip"
        assert(resolved == "https://github.com/coder/coder/releases/download/v" .. version
            .. "/coder_" .. version .. "_" .. upstream_os .. "_" .. alias .. "." .. extension)
    end
    for arch in pairs(entry.sha256) do assert(arches[arch]) end
end
''',
    )
    assert result.returncode == 0, result.stdout + result.stderr


@pytest.mark.isolation
def test_isolation(meta):
    assert_no_exec_xvm(PKG_FILE)
    assert_no_bashrc_modification(PKG_FILE)
    assert_no_direct_path_modification(PKG_FILE)
    assert_no_direct_pkg_manager(PKG_FILE)
    assert_uses_new_api(PKG_FILE)
    assert set(meta.imports) <= {
        "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.system",
        "xim.libxpkg.xvm", "xim.pkgindex.payload",
    }
    assert not re.search(r"\b(?:path\.|os\.host\(|os\.arch\(|raise\(|try\s*\{)", meta.raw_content)


@pytest.mark.index
def test_register():
    assert_xim_add_succeeds(PKG_FILE)


@pytest.fixture(scope="module")
def installed_coder():
    name = under_test(PKG, os.environ.get("XLINGS_TEST_VERSION", VERSION))
    assert_install_succeeds(name, timeout=180)
    subos = Path(xlings_home()) / "subos"
    selected = os.environ.get("XLINGS_TEST_SUBOS", "current")
    if not (subos / selected).is_dir():
        selected = "default"
    shim = subos / selected / "bin" / ("coder.exe" if os.name == "nt" else "coder")
    assert shim.is_file(), f"Missing installed CLI shim: {shim}"
    try:
        yield shim
    finally:
        ok, output = XlingsClient.remove(name)
        assert ok, output
        assert not shim.exists(), f"Uninstall left the CLI shim: {shim}"


@pytest.mark.lifecycle
def test_installed_cli_and_licenses(installed_coder, monkeypatch):
    subos = installed_coder.parents[1].name
    monkeypatch.setenv("XLINGS_TEST_SUBOS", subos)
    assert XvmClient.is_registered(PKG)
    version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
    namespace = under_test(PKG).split(":", 1)[0]
    root = Path(xlings_home()) / "data" / "xpkgs" / f"{namespace}-x-coder" / version
    for file in (installed_coder.name, "LICENSE", "LICENSE.enterprise", "README.md"):
        assert (root / file).is_file(), f"Missing payload file: {root / file}"
    assert "GNU AFFERO GENERAL PUBLIC LICENSE" in (root / "LICENSE").read_text(encoding="utf-8")
    assert "Enterprise Software" in (root / "LICENSE.enterprise").read_text(encoding="utf-8")


def run_coder(shim, tmp_path, *args):
    home = tmp_path / "home"
    home.mkdir(exist_ok=True)
    env = dict(os.environ, HOME=str(home), USERPROFILE=str(home),
               XDG_CONFIG_HOME=str(home / "config"), XDG_CACHE_HOME=str(home / "cache"),
               CODER_CONFIG_DIR=str(home / "coder"))
    result = subprocess.run(
        [str(shim), *args], cwd=tmp_path, env=env, stdin=subprocess.DEVNULL,
        capture_output=True, text=True, encoding="utf-8", timeout=15,
    )
    assert result.returncode == 0, result.stdout + result.stderr
    # Coder initializes an empty goimports cache even for offline commands.
    assert not any(path.is_file() for path in home.rglob("*")), "Offline CLI commands must not persist user configuration"
    return result.stdout + result.stderr


@pytest.mark.verify
def test_version(installed_coder, tmp_path):
    assert os.environ.get("XLINGS_TEST_VERSION", VERSION) in run_coder(installed_coder, tmp_path, "version")


@pytest.mark.verify
def test_offline_completion_prints_without_installing(installed_coder, tmp_path):
    output = run_coder(installed_coder, tmp_path, "completion", "--shell", "bash", "--print")
    assert "complete" in output
    assert "coder" in output
    assert "COMPREPLY" in output
