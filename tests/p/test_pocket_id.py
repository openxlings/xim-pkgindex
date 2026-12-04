"""Tests for the Pocket ID standalone passkey identity provider package."""
import os
import re
import shutil
import subprocess
from pathlib import Path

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
from tests.lib.platform_utils import current_arch, current_platform, under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "pocket-id"
PKG_FILE = "pkgs/p/pocket-id.lua"
VERSION = "2.19.3"
REPO = Path(__file__).resolve().parents[2]
NATIVE = pytest.mark.skipif(
    current_platform() not in {"linux", "macosx", "windows"}
    or current_arch() not in {"x86_64", "arm64"},
    reason="Official Pocket ID binaries cover x86_64 and aarch64 on Linux, macOS and Windows",
)


def _lua(script, *args):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter unavailable")
    result = subprocess.run(
        [lua, "-", PKG_FILE, *map(str, args)], input=script, text=True,
        capture_output=True, cwd=REPO, timeout=20,
    )
    assert result.returncode == 0, result.stdout + result.stderr


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_metadata(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_valid_xvm_node_kinds(meta)
        assert_config_registers_package_name(meta)
        assert_no_typos(PKG_FILE)
        assert meta.spec == "2"
        assert meta.name == PKG
        assert meta.programs == [PKG]
        assert 'licenses = { "BSD-2-Clause" }' in meta.raw_content

    @pytest.mark.static
    def test_official_resource_matrix_and_autoupdate(self):
        _lua(r'''
import = function() end
assert(loadfile(arg[1]))()
assert(package.xvm_enable)
local auto = package.extensions.autoupdate
assert(auto.source == "https://github.com/pocket-id/pocket-id/releases")
assert(not auto.resources.CN)
local layouts = {
    linux = { os = "linux", stem = "pocket-id_linux_", suffix = "" },
    macosx = { os = "darwin", stem = "pocket-id_darwin_", suffix = "" },
    windows = { os = "windows", stem = "pocket-id_windows_", suffix = ".exe" },
}
local aliases = { x86_64 = "amd64", aarch64 = "arm64" }
local count = 0
for platform, layout in pairs(layouts) do
    local section = assert(package.xpm[platform])
    assert(section.latest.ref == "2.19.3")
    local entry = assert(section[section.latest.ref])
    assert(not section.deps, "official standalone binaries have no declared runtime dependencies")
    assert(section.source == "https://github.com/pocket-id/pocket-id/releases/download/v${version}/"
        .. layout.stem .. "${arch_alias}" .. layout.suffix)
    for arch, alias in pairs(aliases) do
        assert(entry.arch_alias[arch] == alias)
        local hash = assert(entry.sha256[arch])
        assert(#hash == 64 and not hash:find("[^0-9a-f]"))
        local url = section.source:gsub("%${version}", "2.19.3"):gsub("%${arch_alias}", alias)
        local official = "https://github.com/pocket-id/pocket-id/releases/download/${tag}/"
            .. layout.stem .. alias .. layout.suffix
        assert(auto.resources.GLOBAL.url[platform][arch] == official)
        assert(url == official:gsub("%${tag}", "v2.19.3"))
        count = count + 1
    end
end
assert(count == 6)
''')

    @pytest.mark.static
    @pytest.mark.parametrize("windows", [False, True])
    def test_installed_requires_the_normalized_binary(self, tmp_path, windows):
        executable = "pocket-id.exe" if windows else "pocket-id"
        (tmp_path / executable).write_bytes(b"fixture executable")
        _lua(r'''
import = function() end
payload = assert(loadfile("libs/payload.lua"))()
assert(loadfile(arg[1]))()
pkginfo = { install_dir = function() return arg[2] end }
local getenv = os.getenv
os.getenv = function(k) if k == "OS" then return arg[3] end return getenv(k) end
os.isfile = function(p)
    local f = io.open(p, "rb")
    if not f then return false end
    f:close()
    return true
end
assert(installed(), "normalized executable must satisfy installed()")
local path = arg[2] .. "/" .. arg[4]
assert(os.rename(path, path .. ".hidden"))
assert(not installed(), "missing executable must not satisfy installed()")
''', tmp_path, "Windows_NT" if windows else "Linux", executable)


@pytest.mark.isolation
def test_hooks_do_not_modify_host_configuration_or_use_private_apis():
    assert_no_exec_xvm(PKG_FILE)
    assert_no_bashrc_modification(PKG_FILE)
    assert_no_direct_path_modification(PKG_FILE)
    assert_no_direct_pkg_manager(PKG_FILE)
    assert_uses_new_api(PKG_FILE)
    source = (REPO / PKG_FILE).read_text(encoding="utf-8")
    imports = re.findall(r'import\("([^"]+)"\)', source)
    assert all(i.startswith("xim.libxpkg.") or i == "xim.pkgindex.payload" for i in imports)
    assert not re.search(r"\b(?:path\.|os\.host\(|is_host\(|raise\(|try\s*\{)", source)


@pytest.mark.index
def test_register_in_isolated_home(tmp_path, monkeypatch):
    monkeypatch.setenv("XLINGS_HOME", str(tmp_path))
    for index in ("xim-pkgindex", "xim-pkgindex-local"):
        shutil.copytree(REPO / "libs", tmp_path / "data" / index / "libs")
    assert_xim_add_succeeds(PKG_FILE)
    assert (tmp_path / "data/xim-pkgindex-local/pkgs/p/pocket-id.lua").is_file()


@NATIVE
@pytest.mark.lifecycle
def test_install():
    assert_install_succeeds(under_test(PKG, VERSION), timeout=240)


@NATIVE
@pytest.mark.verify
def test_installed_shim_version_and_help_are_read_only(tmp_path):
    home = Path(xlings_home())
    version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
    namespace = under_test(PKG).split(":", 1)[0]
    suffix = ".exe" if os.name == "nt" else ""
    binary = "pocket-id" + suffix
    base = home / "subos"
    subos = os.environ.get("XLINGS_TEST_SUBOS") or (
        "current" if (base / "current" / "bin").is_dir() else "default"
    )
    shim = base / subos / "bin" / binary
    payload = home / "data" / "xpkgs" / f"{namespace}-x-pocket-id" / version / binary
    assert shim.is_file(), f"missing Pocket ID xvm shim: {shim}"
    assert payload.is_file(), f"missing normalized Pocket ID executable: {payload}"

    env = os.environ.copy()
    env.update(
        HOME=str(tmp_path), USERPROFILE=str(tmp_path),
        APP_URL="http://127.0.0.1:1411", ENCRYPTION_KEY="package-test-encryption-key",
        DB_CONNECTION_STRING=str(tmp_path / "pocket-id.db"),
        UPLOAD_PATH=str(tmp_path / "uploads"),
        ANALYTICS_DISABLED="true", VERSION_CHECK_DISABLED="true",
        ICON_LIBRARY_URL="disabled", HOST="127.0.0.1", PORT="1411", NO_COLOR="1",
    )
    before = {p.relative_to(tmp_path): p.read_bytes() for p in tmp_path.rglob("*") if p.is_file()}
    for args, expected in ((["version"], version), (["--help"], "Available Commands")):
        result = subprocess.run(
            [str(shim), *args], cwd=tmp_path, env=env, stdin=subprocess.DEVNULL,
            capture_output=True, text=True, encoding="utf-8", timeout=20,
        )
        output = result.stdout + result.stderr
        assert result.returncode == 0, output
        assert expected in output, output
    after = {p.relative_to(tmp_path): p.read_bytes() for p in tmp_path.rglob("*") if p.is_file()}
    assert after == before, "read-only commands must not create config, database or credentials"
