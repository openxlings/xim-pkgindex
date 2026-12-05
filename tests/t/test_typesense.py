"""Tests for the Typesense server package."""
import re
import shutil
import subprocess
from pathlib import Path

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

PKG = "typesense"
PKG_FILE = "pkgs/t/typesense.lua"
VERSION = "30.2"
REPO_ROOT = Path(__file__).resolve().parents[2]


def _run_lua(script, *args):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter is unavailable")
    return subprocess.run(
        [lua, "-", *args],
        input=script,
        text=True,
        capture_output=True,
        cwd=REPO_ROOT,
        check=True,
    ).stdout


class TestStatic:
    @pytest.mark.static
    def test_metadata(self):
        meta = parse_xpkg(PKG_FILE)
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_valid_xvm_node_kinds(meta)
        assert_config_registers_package_name(meta)
        assert_no_typos(PKG_FILE)
        assert meta.name == PKG
        assert meta.spec == "2"
        assert meta.programs == ["typesense-server"]
        assert set(meta.platforms) == {"linux", "macosx"}
        assert meta.has_install and meta.has_installed
        assert meta.has_config and meta.has_uninstall

    @pytest.mark.static
    def test_verified_release_resources(self):
        _run_lua(
            '''
import = function() end
dofile(arg[1])
assert(package.licenses[1] == "GPL-3.0")
assert(package.xvm_enable == true)
assert(package.xpm.source == "https://dl.typesense.org/releases/${version}/typesense-server-${version}-${arch_alias}.tar.gz")
local expected = {
    linux = {
        x86_64 = { alias = "linux-amd64", sha256 = "cd791605e7c6cc7be457794f534cd4b9f9d361781adb10e40020efc22840ebc3" },
        aarch64 = { alias = "linux-arm64", sha256 = "a9b9d6e2927c863900306290e8532c17f66bdff34ef2ad043b24ed4ccec8a6bc" },
    },
    macosx = {
        x86_64 = { alias = "darwin-amd64", sha256 = "6aa4d2d85838e03fdde9dcef4bf1584a46fc1840a215e5cbed288b63365eae75" },
        aarch64 = { alias = "darwin-arm64", sha256 = "7d8d6d0c33930ad20ea23dd184250547b16615944be891b2078e8a075152fa7e" },
    },
}
for platform, arches in pairs(expected) do
    local section = assert(package.xpm[platform], "missing platform: " .. platform)
    assert(section.latest and section.latest.ref == "''' + VERSION + '''")
    local release = assert(section["''' + VERSION + '''"])
    for arch, asset in pairs(arches) do
        assert(release.arch_alias[arch] == asset.alias, "incorrect asset for " .. platform .. "/" .. arch)
        assert(release.sha256[arch] == asset.sha256, "incorrect SHA256 for " .. platform .. "/" .. arch)
        local resolved = package.xpm.source:gsub("%${version}", "''' + VERSION + '''"):gsub("%${arch_alias}", asset.alias)
        assert(resolved == "https://dl.typesense.org/releases/''' + VERSION + '''/typesense-server-''' + VERSION + '''-" .. asset.alias .. ".tar.gz")
    end
    for arch in pairs(release.sha256) do assert(arches[arch], "unexpected architecture: " .. platform .. "/" .. arch) end
    for arch in pairs(release.arch_alias) do assert(arches[arch], "unexpected asset alias: " .. platform .. "/" .. arch) end
end
assert(package.xpm.windows == nil, "Typesense has no native Windows server binary")
''',
            PKG_FILE,
        )

    @pytest.mark.static
    def test_archives_install_only_the_server_binary(self):
        src = (REPO_ROOT / PKG_FILE).read_text(encoding="utf-8")
        assert re.search(
            r'shell\.exec\(\{\s*"tar",\s*"-xzf",\s*pkginfo\.install_file\(\),\s*"-C",\s*install_dir,\s*"typesense-server"\s*\}\)',
            src,
        )


class TestIndex:
    @pytest.mark.index
    def test_xim_add(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestIsolation:
    @pytest.mark.isolation
    def test_no_host_side_effects_or_service_setup(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        src = (REPO_ROOT / PKG_FILE).read_text(encoding="utf-8")
        code = re.sub(r"--[^\n]*", "", src)
        assert not re.search(r"\b(?:systemctl|launchctl|Start-Service|sc\.exe)\b", code, re.IGNORECASE)
        assert not re.search(r"\b(?:TYPESENSE_API_KEY|data-dir|typesense-data)\b", code)
        assert not re.search(r"\bos\.(?:addenv|setenv)\s*\(", code)
        assert set(parse_xpkg(PKG_FILE).imports) == {
            "xim.libxpkg.fs",
            "xim.libxpkg.pkginfo",
            "xim.libxpkg.xvm",
            "xim.pkgindex.payload",
            "xim.pkgindex.shell",
        }
