"""ZeroClaw CLI packaging and config-free command verification."""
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
from tests.lib.xpkg_parser import parse_xpkg

PKG = "zeroclaw"
PKG_FILE = "pkgs/z/zeroclaw.lua"
VERSION = "0.9.0"
REPO = Path(__file__).resolve().parents[2]


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    @pytest.mark.parametrize("check", [
        assert_required_fields,
        assert_valid_spec,
        assert_valid_type,
        assert_valid_xvm_node_kinds,
        assert_config_registers_package_name,
    ])
    def test_metadata(self, meta, check):
        check(meta)

    @pytest.mark.static
    def test_no_typos(self):
        assert_no_typos(PKG_FILE)

    @pytest.mark.static
    def test_official_resource_matrix(self):
        lua = shutil.which("lua5.4") or shutil.which("lua")
        if not lua:
            pytest.skip("Lua is required to evaluate the architecture matrix")
        result = subprocess.run(
            [lua, "-", PKG_FILE],
            input=r'''
import = function() end
dofile(arg[1])
assert(package.spec == "2")
local arches = {
    linux = { "x86_64", "aarch64" },
    macosx = { "x86_64", "aarch64" },
    windows = { "x86_64" },
}
for platform, supported in pairs(arches) do
    local resources = package.xpm[platform]
    local version = resources[resources.latest.ref]
    local templates = package.extensions.autoupdate.resources.GLOBAL.url[platform]
    local count = 0
    for arch, hash in pairs(version.sha256) do
        assert(#hash == 64 and hash:match("^[0-9a-f]+$"))
        assert(templates[arch], platform .. ": missing update resource for " .. arch)
        count = count + 1
    end
    assert(count == #supported, platform .. ": unexpected architecture count")
    for _, arch in ipairs(supported) do
        assert(version.sha256[arch], platform .. ": missing " .. arch)
        local url = resources.source:gsub("%${version}", resources.latest.ref):gsub("%${arch}", arch)
        assert(url:match("^https://github.com/zeroclaw%-labs/zeroclaw/releases/download/v"))
        assert(url:find("zeroclaw-" .. arch, 1, true))
        assert(url:match(platform == "windows" and "%-pc%-windows%-msvc%.zip$"
            or platform == "linux" and "%-unknown%-linux%-musl%.tar%.gz$"
            or "%-apple%-darwin%.tar%.gz$"))
    end
end
''',
            text=True,
            capture_output=True,
            cwd=REPO,
            timeout=10,
        )
        assert result.returncode == 0, result.stdout + result.stderr


class TestIsolation:
    @pytest.mark.isolation
    @pytest.mark.parametrize("check", [
        assert_no_exec_xvm,
        assert_no_bashrc_modification,
        assert_no_direct_path_modification,
        assert_uses_new_api,
        assert_no_direct_pkg_manager,
    ])
    def test_isolation(self, check):
        check(PKG_FILE)

    @pytest.mark.isolation
    def test_portable_hook_api(self, meta):
        assert set(meta.imports) <= {
            "xim.libxpkg.fs",
            "xim.libxpkg.pkginfo",
            "xim.libxpkg.xvm",
            "xim.pkgindex.payload",
            "xim.pkgindex.shell",
        }
        assert not re.search(r"\b(?:path\.|os\.host\(|is_host\(|raise\()", meta.raw_content)


class TestIndex:
    @pytest.mark.index
    def test_add(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test(PKG), timeout=180)


class TestVerify:
    @pytest.mark.verify
    def test_payload_exists(self):
        namespace = under_test(PKG).split(":", 1)[0]
        version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        exe = PKG + (".exe" if os.name == "nt" else "")
        payload = Path(xlings_home()) / "data" / "xpkgs" / f"{namespace}-x-{PKG}" / version / exe
        assert payload.is_file(), f"Missing CLI payload: {payload}"
        assert payload.stat().st_size > 0

    @pytest.mark.verify
    @pytest.mark.parametrize(("args", "expected"), [
        (("--version",), "version"),
        (("--help",), "Usage:"),
        (("completions", "bash"), "complete"),
    ])
    def test_config_free_commands(self, tmp_path, args, expected):
        home = tmp_path / "home"
        home.mkdir()
        env = os.environ.copy()
        env.update({
            "HOME": str(home),
            "USERPROFILE": str(home),
            "XDG_CONFIG_HOME": str(home / "config"),
            "XDG_DATA_HOME": str(home / "data"),
            "XDG_CACHE_HOME": str(home / "cache"),
        })
        bindir = Path(xlings_home()) / "subos" / os.environ.get("XLINGS_TEST_SUBOS", "current") / "bin"
        if not bindir.is_dir():
            bindir = bindir.parent.parent / "default" / "bin"
        shim = bindir / (PKG + (".exe" if os.name == "nt" else ""))
        assert shim.is_file(), f"Missing CLI shim: {shim}"
        result = subprocess.run(
            [str(shim), "--config-dir", str(home / "zeroclaw"), *args],
            env=env,
            cwd=tmp_path,
            capture_output=True,
            text=True,
            encoding="utf-8",
            timeout=30,
        )
        output = result.stdout + result.stderr
        assert result.returncode == 0, output
        if expected == "version":
            version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
            assert f"zeroclaw {version}" in output.lower(), output
        else:
            assert expected in output, output
        assert not list(home.rglob("*")), "Read-only CLI command created user configuration"
