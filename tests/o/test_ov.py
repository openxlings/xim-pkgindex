"""Metadata, isolation and offline functional checks for the ov pager."""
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

PKG_FILE = "pkgs/o/ov.lua"
ROOT = Path(__file__).resolve().parents[2]


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_metadata(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert meta.spec == "2"
        assert_valid_type(meta)
        assert meta.programs == ["ov"]
        assert set(meta.platforms) == {"linux", "macosx", "windows"}
        assert meta.has_installed and meta.has_install and meta.has_uninstall
        assert meta.has_xvm_enable

    @pytest.mark.static
    def test_registration(self, meta):
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)
        assert_no_typos(PKG_FILE)

    @pytest.mark.static
    def test_complete_architecture_resources(self):
        lua = shutil.which("lua5.4") or shutil.which("lua")
        if not lua:
            pytest.skip("Lua is needed to evaluate declarative resource tables")
        script = '''
import = function() end
assert(loadfile(arg[1]))()
local update = package.extensions.autoupdate
assert(update.source == "https://github.com/noborus/ov/releases")
assert(update.resources.GLOBAL.required == true)
for platform, upstream in pairs({linux="linux", macosx="darwin", windows="windows"}) do
    local resource = assert(package.xpm[platform])
    local version = resource.latest.ref
    local entry = assert(resource[version])
    for _, arch in ipairs({"x86_64", "aarch64"}) do
        local hash = assert(entry.sha256[arch])
        assert(#hash == 64 and hash:match("^[0-9a-f]+$"))
        local url = resource.source:gsub("%${version}", version)
            :gsub("%${arch_alias}", entry.arch_alias[arch])
        local template = assert(update.resources.GLOBAL.url[platform][arch])
        local expected = template:gsub("%${tag}", "v" .. version)
            :gsub("%${version}", version)
        assert(url == expected, platform .. "/" .. arch .. " resource drift")
        assert(url:find("_" .. upstream .. "_", 1, true))
    end
end
'''
        result = subprocess.run(
            [lua, "-", str(ROOT / PKG_FILE)], input=script,
            capture_output=True, text=True, timeout=10,
        )
        assert result.returncode == 0, result.stdout + result.stderr


class TestIsolation:
    @pytest.mark.isolation
    @pytest.mark.parametrize("check", [
        assert_no_exec_xvm,
        assert_no_bashrc_modification,
        assert_no_direct_path_modification,
        assert_no_direct_pkg_manager,
        assert_uses_new_api,
    ])
    def test_isolation(self, check):
        check(PKG_FILE)

    @pytest.mark.isolation
    def test_portable_hook_api(self, meta):
        assert set(meta.imports) <= {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.system",
            "xim.libxpkg.xvm", "xim.pkgindex.payload",
        }
        assert not re.search(r"\b(?:path\.|is_host\(|os\.host\(|raise\()", meta.raw_content)


class TestIndex:
    @pytest.mark.index
    def test_registration(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test("ov"))


class TestVerify:
    @pytest.mark.verify
    def test_version(self):
        result = subprocess.run(
            ["ov", "--version"], capture_output=True, text=True, timeout=15,
        )
        assert result.returncode == 0, result.stdout + result.stderr
        assert os.environ.get("XLINGS_TEST_VERSION", "0.55.0") in result.stdout

    @pytest.mark.verify
    def test_redirected_file_and_stdin(self, tmp_path):
        # Redirected output is a documented noninteractive mode; no TTY,
        # network, persistent configuration or background process is required.
        content = "ov package smoke\nUnicode: café 日本語\nlast line\n"
        source = tmp_path / "input.txt"
        source.write_text(content, encoding="utf-8")
        config = tmp_path / "config.yaml"
        config.write_text("{}\n", encoding="utf-8")
        for args, stdin in [([str(source)], None), ([], content)]:
            result = subprocess.run(
                ["ov", "--config", str(config), *args], input=stdin,
                capture_output=True, text=True, encoding="utf-8", timeout=15,
            )
            assert result.returncode == 0, result.stdout + result.stderr
            assert result.stdout == content

    @pytest.mark.verify
    def test_missing_file_reports_failure(self, tmp_path):
        result = subprocess.run(
            ["ov", str(tmp_path / "missing.txt")],
            capture_output=True, text=True, timeout=15,
        )
        assert result.returncode != 0
        assert "missing.txt" in result.stderr
