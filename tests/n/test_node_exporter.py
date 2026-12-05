"""Tests for the node-exporter package."""
import os
from pathlib import Path
import re
import shutil
import subprocess

import pytest

from tests.lib.xpkg_parser import parse_xpkg
from tests.lib.assertions import (
    assert_config_registers_package_name,
    assert_install_succeeds,
    assert_no_bashrc_modification,
    assert_no_direct_path_modification,
    assert_no_direct_pkg_manager,
    assert_no_exec_xvm,
    assert_no_typos,
    assert_platform_supported,
    assert_required_fields,
    assert_uses_new_api,
    assert_valid_spec,
    assert_valid_type,
    assert_valid_xvm_node_kinds,
    assert_xim_add_succeeds,
    assert_xvm_registered,
    assert_xvm_shim_exists,
)
from tests.lib.platform_utils import skip_if_not, under_test, xlings_home

PKG = "node-exporter"
PKG_FILE = "pkgs/n/node-exporter.lua"
VERSION = "1.13.1"
REPO = Path(__file__).resolve().parents[2]


def _run_lua(script: str, *args: str) -> str:
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter is unavailable")
    return subprocess.run(
        [lua, "-", *args],
        input=script,
        text=True,
        capture_output=True,
        check=True,
        cwd=REPO,
    ).stdout


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_required_fields(self, meta):
        assert_required_fields(meta)

    @pytest.mark.static
    def test_valid_spec(self, meta):
        assert_valid_spec(meta)
        assert meta.spec == "2"

    @pytest.mark.static
    def test_valid_type(self, meta):
        assert_valid_type(meta)

    @pytest.mark.static
    def test_no_typos(self):
        assert_no_typos(PKG_FILE)

    @pytest.mark.static
    def test_valid_xvm_node_kinds(self, meta):
        assert_valid_xvm_node_kinds(meta)

    @pytest.mark.static
    def test_config_registers_package_name(self, meta):
        assert_config_registers_package_name(meta)

    @pytest.mark.static
    def test_supported_platforms(self, meta):
        assert_platform_supported(meta, "linux")
        assert_platform_supported(meta, "macosx")
        assert set(meta.platforms) == {"linux", "macosx"}

    @pytest.mark.static
    def test_platforms_arches_sha256_and_autoupdate(self):
        _run_lua(
            r'''
import = function() end
assert(loadfile(arg[1]))()
assert(package.spec == "2")
assert(package.ci == nil, "ci.mirror superseded by explicit CN legs")
for _, p in ipairs({"linux", "macosx"}) do
    assert(package.xpm[p].source and package.xpm[p].source.CN, "CN leg on " .. p)
end
assert(package.xvm_enable == true)
assert(package.programs and #package.programs == 1 and package.programs[1] == "node_exporter")

local au = assert(package.extensions and package.extensions.autoupdate)
assert(au.source == "https://github.com/prometheus/node_exporter/releases")
assert(au.resources and au.resources.GLOBAL and au.resources.GLOBAL.required == true)
local global_url = assert(au.resources.GLOBAL.url)
local expected = {
    linux = { x86_64 = "amd64", aarch64 = "arm64", os = "linux" },
    macosx = { x86_64 = "amd64", aarch64 = "arm64", os = "darwin" },
}
local seen_hashes = {}
local seen_files = {}
for platform, info in pairs(expected) do
    local section = assert(package.xpm[platform], "missing xpm." .. platform)
    assert(not section.deps, "static Go binaries must not declare runtime deps")
    local version = assert(section.latest and section.latest.ref)
    assert(version == "1.13.1")
    local entry = assert(section[version])
    for arch, alias in pairs({x86_64 = "amd64", aarch64 = "arm64"}) do
        assert(entry.arch_alias and entry.arch_alias[arch] == alias)
        local digest = assert(entry.sha256 and entry.sha256[arch])
        assert(#digest == 64 and digest:match("^[0-9a-f]+$"))
        assert(not seen_hashes[digest], "duplicate SHA256")
        seen_hashes[digest] = true
        local tmpl = assert(global_url[platform] and global_url[platform][arch])
        assert(tmpl:find("${tag}", 1, true) and tmpl:find("${version}", 1, true))
        local resolved_au = tmpl:gsub("%${tag}", "v" .. version):gsub("%${version}", version)
        local resolved_xpm = section.source.GLOBAL:gsub("%${version}", version):gsub("%${arch_alias}", alias)
        assert(resolved_au == resolved_xpm, "autoupdate/xpm URL mismatch")
        local filename = resolved_xpm:match("([^/]+)$")
        assert(filename:match("^node_exporter%-1%.13%.1%." .. info.os .. "%-" .. alias .. "%.tar%.gz$"))
        assert(not seen_files[filename], "duplicate asset filename")
        seen_files[filename] = true
    end
end
assert(package.xpm.windows == nil, "node-exporter has no Windows release")
''',
            PKG_FILE,
        )

    @pytest.mark.static
    def test_hooks_payload_and_registration(self):
        _run_lua(
            r'''
import = function() end
winpath = assert(loadfile("libs/winpath.lua"))()
payload = assert(loadfile("libs/payload.lua"))()
assert(loadfile(arg[1]))()

local files, dirs, moves, adds, removes = {}, {}, {}, {}, {}
local root = "/xpkgs/node-exporter/1.13.1"
local extracted = "/cache/node_exporter-1.13.1.linux-amd64"
pkginfo = {
    name = function() return "node-exporter" end,
    version = function() return "1.13.1" end,
    install_file = function() return extracted .. ".tar.gz" end,
    install_dir = function() return root end,
}
dirs[extracted] = true
os.host = function() return "linux" end
os.getenv = function() return nil end
os.isfile = function(path) return files[path] == true end
os.isdir = function(path) return dirs[path] == true end
os.tryrm = function(path) dirs[path] = nil end
os.mv = function(src, dst)
    table.insert(moves, {src, dst})
    dirs[src] = nil
    dirs[dst] = true
    for _, name in ipairs({"node_exporter", "LICENSE", "NOTICE"}) do
        files[dst .. "/" .. name] = true
    end
end
fs = {mkdir_p = function(path) dirs[path] = true end}
log = {info = function() end}
xvm = {
    add = function(name, options) table.insert(adds, {name, options}) end,
    remove = function(name) table.insert(removes, name) end,
}

assert(not installed())
assert(install())
assert(#moves == 1 and moves[1][1] == extracted and moves[1][2] == root)
assert(installed())
files[root .. "/node_exporter"] = nil
assert(not installed(), "installed() accepted a missing exporter binary")
files[root .. "/node_exporter"] = true
files[root .. "/LICENSE"] = nil
assert(not installed(), "installed() accepted missing LICENSE")
files[root .. "/LICENSE"] = true

assert(config())
assert(#adds == 2)
assert(adds[1][1] == "node-exporter" and adds[1][2].type == "group")
assert(adds[2][1] == "node_exporter" and adds[2][2].bindir == root)
assert(adds[2][2].binding == "node-exporter@1.13.1")
assert(uninstall())
assert(#removes == 2 and removes[1] == "node_exporter" and removes[2] == "node-exporter")
''',
            PKG_FILE,
        )


class TestIndex:
    @pytest.mark.index
    def test_xim_add(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestIsolation:
    @pytest.mark.isolation
    def test_no_exec_xvm(self):
        assert_no_exec_xvm(PKG_FILE)

    @pytest.mark.isolation
    def test_no_bashrc(self):
        assert_no_bashrc_modification(PKG_FILE)

    @pytest.mark.isolation
    def test_no_path_modification(self):
        assert_no_direct_path_modification(PKG_FILE)

    @pytest.mark.isolation
    def test_new_api(self):
        assert_uses_new_api(PKG_FILE)

    @pytest.mark.isolation
    def test_no_direct_pkg_manager(self):
        assert_no_direct_pkg_manager(PKG_FILE)

    @pytest.mark.isolation
    def test_portable_lua_and_libxpkg_only(self):
        source = (REPO / PKG_FILE).read_text(encoding="utf-8")
        assert set(re.findall(r'import\("([^"]+)"\)', source)) <= {
            "xim.libxpkg.pkginfo",
            "xim.libxpkg.xvm",
            "xim.pkgindex.payload",
        }
        assert not re.search(r'\b(?:path\.|is_host\(|os\.host\(|raise\()', source)


class TestLifecycle:
    @pytest.mark.lifecycle
    @skip_if_not("linux")
    def test_install(self):
        assert_install_succeeds(under_test(PKG), timeout=180)


@skip_if_not("linux")
class TestVerify:
    def _bindir(self) -> Path:
        base = Path(xlings_home()) / "subos"
        for name in ("current", "default"):
            candidate = base / name / "bin"
            if candidate.is_dir():
                return candidate
        return base / os.environ.get("XLINGS_TEST_SUBOS", "current") / "bin"

    def _shim_path(self) -> Path:
        shim = self._bindir() / "node_exporter"
        assert shim.is_file(), f"Missing installed node_exporter shim: {shim}"
        return shim

    @pytest.mark.verify
    def test_version(self):
        expected = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        result = subprocess.run(
            [str(self._shim_path()), "--version"],
            capture_output=True,
            text=True,
            check=True,
            timeout=30,
        )
        assert f"version {expected}" in result.stdout + result.stderr

    @pytest.mark.verify
    def test_xvm_registration_and_no_fake_package_shim(self):
        assert_xvm_registered(PKG)
        assert_xvm_shim_exists("node_exporter")
        assert not (self._bindir() / "node-exporter").exists()
