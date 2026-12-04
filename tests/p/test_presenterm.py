"""presenterm: archive contract, isolation, registration and offline CLI checks.

HTML export, theme selection and command discovery are noninteractive. They do
not verify interactive slide rendering, image protocols, or optional tools.
"""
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
from tests.lib.platform_utils import under_test
from tests.lib.xpkg_parser import parse_xpkg

PKG = "presenterm"
PKG_FILE = "pkgs/p/presenterm.lua"
VERSION = "0.16.1"
ROOT = Path(__file__).resolve().parents[2]


def run_lua(script):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter required for recipe contract tests")
    result = subprocess.run(
        [lua, "-", str(ROOT / PKG_FILE)], input=script,
        capture_output=True, text=True, timeout=10,
    )
    assert result.returncode == 0, result.stdout + result.stderr


@pytest.mark.static
class TestStatic:
    def test_metadata(self):
        meta = parse_xpkg(PKG_FILE)
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_no_typos(PKG_FILE)
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)
        assert meta.spec == "2"
        assert meta.programs == [PKG]
        assert set(meta.platforms) == {"linux", "macosx", "windows"}
        assert meta.has_installed and meta.has_install and meta.has_config and meta.has_uninstall

    def test_resource_matrix(self):
        run_lua('''
import = function() end
dofile(arg[1])
assert(package.xvm_enable)
assert(package.licenses[1] == "BSD-2-Clause")
assert(#package.archs == 2)
local arches = { linux = { "x86_64", "aarch64" },
                 macosx = { "x86_64", "aarch64" }, windows = { "x86_64" } }
local targets = { linux = "unknown-linux-musl.tar.gz",
                  macosx = "apple-darwin.tar.gz", windows = "pc-windows-msvc.zip" }
for platform, supported in pairs(arches) do
    local matrix = package.xpm[platform]
    assert(matrix.latest.ref == "0.16.1")
    local hashes = matrix["0.16.1"].sha256
    local count = 0
    for arch, hash in pairs(hashes) do
        count = count + 1
        assert(#hash == 64 and hash:match("^[0-9a-f]+$"))
    end
    assert(count == #supported)
    for _, arch in ipairs(supported) do assert(hashes[arch]) end
    assert(matrix.source == "https://github.com/mfontanini/presenterm/releases/download/v${version}/presenterm-${version}-${arch}-" .. targets[platform])
end
assert(package.xpm.linux.deps == nil)
assert(package.xpm.macosx.deps == nil)
assert(package.xpm.windows.deps.runtime[1] == "xim:vcruntime")
''')

    def test_hooks_assert_payload_and_register_symmetrically(self):
        run_lua('''
import = function() end
local archive = "/cache/presenterm.tar.gz"
local expected
local copied = {}
local registered, removed
pkginfo = {
    install_file = function() return archive end,
    install_dir = function() return "/install/presenterm" end,
    version = function() return "0.16.1" end,
    dep_install_dir = function(name) assert(name == "xim:vcruntime"); return "/crt" end,
}
fs = { files = function(dir) assert(dir == "/crt/bin"); return { "/crt/bin/vcruntime140.dll" } end }
os.cp = function(src, dst) copied[src] = dst end
payload = {
    present = function(files) expected = files; return false end,
    unpack = function(opt) assert(opt.extracted == "presenterm-0.16.1" and opt.strip == 1) end,
    require = function(files)
        assert(table.concat(files, ",") == table.concat(expected, ","))
        if archive:match("%.zip$") then
            assert(copied["/crt/bin/vcruntime140.dll"] == "/install/presenterm")
        end
    end,
}
xvm = {
    add = function(name, opt) registered = name; assert(opt.bindir == "/install/presenterm") end,
    remove = function(name) removed = name end,
}
dofile(arg[1])
assert(installed() == false)
assert(table.concat(expected, ",") == "presenterm,LICENSE,README.md")
assert(install())
archive = "/cache/presenterm.zip"
assert(installed() == false)
assert(table.concat(expected, ",") == "presenterm.exe,LICENSE,README.md,vcruntime140.dll")
assert(install())
payload.require = function() error("missing payload") end
assert(not pcall(install), "missing payload must fail installation")
assert(config() and uninstall())
assert(registered == "presenterm" and removed == registered)
''')


@pytest.mark.isolation
class TestIsolation:
    @pytest.mark.parametrize("check", [
        assert_no_exec_xvm, assert_no_bashrc_modification,
        assert_no_direct_path_modification, assert_uses_new_api,
        assert_no_direct_pkg_manager,
    ])
    def test_isolation(self, check):
        check(PKG_FILE)

    def test_only_supported_apis(self):
        source = (ROOT / PKG_FILE).read_text()
        assert set(re.findall(r'import\("([^"]+)"\)', source)) == {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.xvm", "xim.pkgindex.payload",
        }
        assert not re.search(r'\b(?:path\.|os\.host\(|os\.arch\(|os\.curdir\(|raise\(|is_host\()', source)


@pytest.mark.index
class TestIndex:
    def test_registration(self):
        assert_xim_add_succeeds(PKG_FILE)


@pytest.mark.lifecycle
class TestLifecycle:
    def test_install(self):
        assert_install_succeeds(under_test(PKG), timeout=120)


@pytest.mark.verify
class TestVerify:
    def test_version(self):
        result = subprocess.run([PKG, "--version"], capture_output=True, text=True, timeout=10)
        assert result.returncode == 0, result.stderr
        assert f"presenterm {os.environ.get('XLINGS_TEST_VERSION', VERSION)}" in result.stdout

    def test_offline_theme_selection(self, tmp_path):
        config = tmp_path / "config.yaml"
        config.write_text("defaults:\n  theme: light\n")
        for extra, expected in [([], "light"), (["--theme", "dark"], "dark")]:
            result = subprocess.run(
                [PKG, "--config-file", str(config), "--current-theme", *extra],
                capture_output=True, text=True, timeout=10,
                env={**os.environ, "XDG_CONFIG_HOME": str(tmp_path)},
            )
            assert result.returncode == 0, result.stdout + result.stderr
            assert result.stdout.strip() == expected

    def test_offline_comment_commands(self):
        result = subprocess.run([PKG, "--list-comment-commands"], capture_output=True, text=True, timeout=10)
        assert result.returncode == 0, result.stderr
        assert "end_slide" in result.stdout and "pause" in result.stdout

    def test_offline_html_export(self, tmp_path):
        config = tmp_path / "config.yaml"
        config.write_text(
            "defaults:\n  theme: dark\n  image_protocol: ascii-blocks\n"
            "export:\n  dimensions:\n    rows: 24\n    columns: 80\n"
        )
        slides = tmp_path / "slides.md"
        slides.write_text(
            "# Offline presentation\n\nPackage verification\n\n"
            "<!-- end_slide -->\n\n# Second slide\n\nNo external renderers\n"
        )
        output = tmp_path / "slides.html"
        result = subprocess.run(
            [PKG, "--config-file", str(config), "--export-html", str(slides),
             "--output", str(output)],
            capture_output=True, text=True, timeout=15,
            env={**os.environ, "XDG_CONFIG_HOME": str(tmp_path)},
        )
        assert result.returncode == 0, result.stdout + result.stderr
        html = output.read_text()
        assert "Package verification" in html
        assert "No external renderers" in html
        assert "<html" in html
