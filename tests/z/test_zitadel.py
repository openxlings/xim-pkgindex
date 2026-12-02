"""Static and offline lifecycle tests for the Zitadel CLI package."""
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
    assert_xvm_registered,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "zitadel"
PKG_FILE = "pkgs/z/zitadel.lua"
VERSION = "4.21.0"


def _run_lua(script, *args):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter is unavailable")
    result = subprocess.run(
        [lua, "-", *map(str, args)],
        input=script,
        text=True,
        capture_output=True,
        check=False,
    )
    assert result.returncode == 0, result.stdout + result.stderr
    return result.stdout


def _shim():
    suffix = ".exe" if os.name == "nt" else ""
    root = Path(xlings_home()) / "subos"
    selected = os.environ.get("XLINGS_TEST_SUBOS")
    names = [selected] if selected else ["current", "default"]
    for name in names:
        if name:
            candidate = root / name / "bin" / (PKG + suffix)
            if candidate.is_file():
                return candidate
    raise AssertionError(f"missing installed Zitadel shim under {root}")


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    @pytest.mark.parametrize("check", [
        assert_required_fields,
        assert_valid_spec,
        assert_valid_type,
        assert_config_registers_package_name,
        assert_valid_xvm_node_kinds,
    ])
    def test_metadata(self, meta, check):
        check(meta)

    @pytest.mark.static
    def test_no_typos(self):
        assert_no_typos(PKG_FILE)

    @pytest.mark.static
    def test_official_resources_and_autoupdate(self):
        _run_lua(
            '''
import = function() end
dofile(arg[1])
local version = arg[2]
assert(package.repo == "https://github.com/zitadel/zitadel")
assert(package.licenses[1] == "AGPL-3.0")
assert(package.archs[1] == "x86_64" and package.archs[2] == "aarch64")
assert(package.programs[1] == "zitadel")
local aliases = { x86_64 = "amd64", aarch64 = "arm64" }
local upstream_os = { linux = "linux", macosx = "darwin", windows = "windows" }
local au = assert(package.extensions and package.extensions.autoupdate)
assert(au.source == "https://github.com/zitadel/zitadel/releases")
assert(au.resources.GLOBAL.required == true)
for _, platform in ipairs({"linux", "macosx", "windows"}) do
    local section = assert(package.xpm[platform], "missing xpm." .. platform)
    assert(section.latest.ref == version)
    local entry = assert(section[version])
    assert(section.source == "https://github.com/zitadel/zitadel/releases/download/v${version}/zitadel-" .. upstream_os[platform] .. "-${arch_alias}.tar.gz")
    for _, arch in ipairs({"x86_64", "aarch64"}) do
        assert(entry.arch_alias[arch] == aliases[arch])
        local sha = assert(entry.sha256[arch], "missing checksum for " .. platform .. "/" .. arch)
        assert(#sha == 64 and sha:match("^%x+$"), "invalid checksum for " .. platform .. "/" .. arch)
        local url = assert(au.resources.GLOBAL.url[platform][arch])
        assert(url == "https://github.com/zitadel/zitadel/releases/download/${tag}/zitadel-" .. upstream_os[platform] .. "-" .. aliases[arch] .. ".tar.gz")
    end
end
''',
            PKG_FILE,
            VERSION,
        )

    @pytest.mark.static
    def test_install_hooks_match_real_archive_layout(self):
        script = '''
import = function() end
local archive = arg[2]
local expected_root = arg[3]
local expected_exe = arg[4]
local windows = arg[5] == "windows"
local unpacked, required, chmod_calls = 0, 0, 0
local added, removed
pkginfo = {
    install_file = function() return archive end,
    install_dir = function() return "/install/zitadel" end,
}
payload = {
    unpack = function(opt)
        unpacked = unpacked + 1
        assert(opt.extracted == expected_root)
    end,
    require = function(files)
        required = required + 1
        assert(#files == 1 and files[1] == expected_exe)
    end,
}
shell = {
    exec = function(argv)
        chmod_calls = chmod_calls + 1
        assert(#argv == 3 and argv[1] == "chmod" and argv[2] == "+x")
        assert(argv[3] == "/install/zitadel/" .. expected_exe)
    end,
}
xvm = {
    add = function(name, opt)
        added = { name, opt }
    end,
    remove = function(name)
        removed = name
    end,
}
dofile(arg[1])
assert(install() == true)
assert(unpacked == 1 and required == 2)
assert(chmod_calls == (windows and 0 or 1))
local exists = false
os.isfile = function(path)
    return exists and path == "/install/zitadel/" .. expected_exe
end
assert(installed() == false)
exists = true
assert(installed() == true)
assert(config() == true)
assert(added[1] == "zitadel" and added[2].bindir == "/install/zitadel")
assert(uninstall() == true and removed == "zitadel")
'''
        for archive, root, exe, platform in [
            ("/cache/zitadel-linux-amd64.tar.gz", "zitadel-linux-amd64", "zitadel", "linux"),
            ("/cache/zitadel-darwin-arm64.tar.gz", "zitadel-darwin-arm64", "zitadel", "macosx"),
            (r"C:\cache\zitadel-windows-amd64.tar.gz", "zitadel-windows-amd64", "zitadel.exe", "windows"),
        ]:
            _run_lua(script, PKG_FILE, archive, root, exe, platform)


class TestIsolation:
    @pytest.mark.isolation
    @pytest.mark.parametrize("check", [
        assert_no_bashrc_modification,
        assert_no_direct_path_modification,
        assert_no_direct_pkg_manager,
        assert_no_exec_xvm,
        assert_uses_new_api,
    ])
    def test_subos_compliance(self, check):
        check(PKG_FILE)

    @pytest.mark.isolation
    def test_portable_hooks(self, meta):
        assert set(meta.imports) <= {
            "xim.libxpkg.pkginfo", "xim.libxpkg.xvm",
            "xim.pkgindex.payload", "xim.pkgindex.shell",
        }
        assert not re.search(
            r"\b(?:path\.|is_host\(|try\s*\{|raise\(|os\.(?:host|arch|curdir|exists|execv|files)\()",
            meta.raw_content,
        )


class TestIndex:
    @pytest.mark.index
    def test_register(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test(PKG, VERSION), timeout=300)


class TestVerify:
    @pytest.mark.verify
    def test_version_and_help_are_offline(self):
        binary = _shim()
        version = subprocess.run(
            [str(binary), "--version"], capture_output=True, text=True,
            encoding="utf-8", errors="replace", timeout=15,
        )
        version_output = version.stdout + version.stderr
        assert version.returncode == 0, version_output
        assert f"zitadel version v{VERSION}" in version_output

        help_result = subprocess.run(
            [str(binary), "--help"], capture_output=True, text=True,
            encoding="utf-8", errors="replace", timeout=15,
        )
        help_output = help_result.stdout + help_result.stderr
        assert help_result.returncode == 0, help_output
        assert "Usage:" in help_output and "start" in help_output

    @pytest.mark.verify
    def test_xvm_registered(self):
        assert_xvm_registered(PKG)
