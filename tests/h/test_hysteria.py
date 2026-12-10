"""Hysteria's official single-file CLI distribution; no proxy is started."""
from pathlib import Path
import re
import shutil
import subprocess

import pytest

from tests.lib.assertions import (
    assert_required_fields, assert_valid_spec, assert_valid_type, assert_no_typos,
    assert_valid_xvm_node_kinds, assert_config_registers_package_name,
    assert_no_exec_xvm, assert_no_bashrc_modification,
    assert_no_direct_path_modification, assert_uses_new_api,
    assert_no_direct_pkg_manager, assert_xim_add_succeeds,
    assert_install_succeeds, assert_xvm_registered,
)
from tests.lib.platform_utils import under_test
from tests.lib.xpkg_parser import parse_xpkg

PKG = "hysteria"
PKG_FILE = "pkgs/h/hysteria.lua"


def _run_lua(script):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter is unavailable")
    subprocess.run([lua, "-", PKG_FILE], input=script, text=True,
                   capture_output=True, check=True, timeout=10)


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
        assert_no_typos(PKG_FILE)
        assert_valid_xvm_node_kinds(meta)
        assert_config_registers_package_name(meta)

    @pytest.mark.static
    def test_resources_and_slash_tag(self):
        _run_lua('''
import = function() end
dofile(arg[1])
local arches = {x86_64 = "amd64", aarch64 = "arm64"}
local upstream_os = {linux = "linux", macosx = "darwin", windows = "windows"}
local auto = package.extensions.autoupdate
assert(auto.source == "https://github.com/HyNetworks/hysteria/releases")
assert(auto.resources.CN == nil)
for platform, target in pairs(upstream_os) do
    local p = package.xpm[platform]
    assert(p.latest.ref == "2.14.0")
    for arch, alias in pairs(arches) do
        local hash = p["2.14.0"].sha256[arch]
        assert(#hash == 64 and hash:match("^[0-9a-f]+$"))
        assert(p["2.14.0"].arch_alias[arch] == alias)
        local expected = "https://github.com/HyNetworks/hysteria/releases/download/app/v2.14.0/hysteria-" .. target .. "-" .. alias .. (platform == "windows" and ".exe" or "")
        local url = p.source:gsub("%${version}", "2.14.0"):gsub("%${arch_alias}", alias)
        assert(url == expected)
        local update = auto.resources.GLOBAL.url[platform][arch]:gsub("%${tag}", "app/v2.14.0")
        assert(update == expected)
        assert(not url:find("avx"))
    end
end
''')

    @pytest.mark.static
    def test_raw_binary_install_and_payload_checks(self):
        _run_lua('''
import = function() end
dofile(arg[1])
for _, suffix in ipairs({"", ".exe"}) do
    local src = "/cache/hysteria-linux-amd64" .. suffix
    local dst = "/pkg/hysteria" .. suffix
    local files = {[src] = true}
    local commands, required = {}, {}
    pkginfo = {install_file = function() return src end, install_dir = function() return "/pkg" end}
    os.isfile = function(file) return files[file] == true end
    os.tryrm = function(dir) assert(dir == "/pkg") end
    fs = {mkdir_p = function(dir) assert(dir == "/pkg") end}
    os.mv = function(from, to)
        assert(from == src and to == dst)
        files[from], files[to] = nil, true
    end
    system = {exec = function(cmd) commands[#commands + 1] = cmd end}
    payload = {
        require = function(names)
            required = names
            assert(files["/pkg/" .. names[1]])
        end,
        present = function(names) return files["/pkg/" .. names[1]] == true end,
    }
    assert(not installed())
    assert(install())
    assert(installed())
    assert(required[1] == "hysteria" .. suffix)
    assert(#commands == (suffix == "" and 1 or 0))
    if suffix == "" then assert(commands[1] == 'chmod +x "/pkg/hysteria"') end
    files[dst] = nil
    assert(not installed())
    local ok, err = pcall(install)
    assert(not ok and err:find("downloaded binary missing", 1, true))

    files[src] = true
    os.mv = function() end
    ok = pcall(install)
    assert(not ok, "a missing installed payload must fail")
end
''')

    @pytest.mark.static
    def test_registration_and_cleanup(self):
        _run_lua('''
import = function() end
dofile(arg[1])
local added, removed = false, false
pkginfo = {install_dir = function() return "/pkg" end}
xvm = {
    add = function(name, opt) assert(name == "hysteria" and opt.bindir == "/pkg"); added = true end,
    remove = function(name) assert(name == "hysteria"); removed = true end,
}
assert(config() and added)
assert(uninstall() and removed)
''')


class TestIsolation:
    @pytest.mark.isolation
    def test_isolation(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        src = Path(PKG_FILE).read_text(encoding="utf-8")
        assert set(re.findall(r'import\("([^"]+)"\)', src)) <= {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.system",
            "xim.libxpkg.xvm", "xim.pkgindex.payload",
        }
        assert not re.search(r'\b(?:path\.|is_host\(|os\.host\(|raise\()', src)
        assert not re.search(r'(?:system\.exec|os\.exec).*\b(?:server|client|iptables|systemctl|sudo)\b', src)


class TestIndex:
    @pytest.mark.index
    def test_registration(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test(PKG))


class TestVerify:
    @pytest.mark.verify
    def test_version(self):
        proc = subprocess.run(["hysteria", "version"], text=True,
                              capture_output=True, timeout=10)
        assert proc.returncode == 0, proc.stdout + proc.stderr
        assert "v2.14.0" in proc.stdout + proc.stderr

    @pytest.mark.verify
    def test_help(self):
        proc = subprocess.run(["hysteria", "--help"], text=True,
                              capture_output=True, timeout=10)
        assert proc.returncode == 0, proc.stdout + proc.stderr
        assert "Available Commands:" in proc.stdout + proc.stderr

    @pytest.mark.verify
    def test_registered(self):
        assert_xvm_registered("hysteria")
