"""NPS server resource matrix, runtime data and isolated lifecycle."""
from pathlib import Path
import re
import shutil
import subprocess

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
    assert_xim_add_succeeds,
)
from tests.lib.xpkg_parser import parse_xpkg


PKG_FILE = "pkgs/n/nps.lua"
ROOT = Path(__file__).resolve().parents[2]
VERSION = "0.26.10"
RESOURCES = {
    "x86_64": ("amd64", "1d68ea2c7d6916f63ddfac248582985ba54afd069893d5ba03949411d8e2cc5b"),
    "aarch64": ("arm64", "4fe6786d26914cdb10b7a05006653d3563d229a8fc0c7275aed25f65982035e5"),
}
REQUIRED_FILES = (
    "nps",
    "conf/nps.conf",
    "conf/tasks.json",
    "conf/clients.json",
    "conf/hosts.json",
    "conf/server.key",
    "conf/server.pem",
    "web/views/public/layout.html",
    "web/views/login/index.html",
    "web/static/page/languages.xml",
    "web/static/js/jquery-3.4.1.min.js",
    "web/static/css/style.css",
    "web/static/webfonts/fa-solid-900.woff2",
)


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


@pytest.fixture(scope="module")
def run_lua():
    lua = shutil.which("lua5.4") or shutil.which("lua")
    assert lua, "Lua is required to evaluate the NPS recipe"

    def run(source, *args):
        prelude = r'''
function import(name)
    assert(name == "xim.libxpkg.pkginfo" or name == "xim.libxpkg.xvm"
           or name == "xim.libxpkg.log", name)
end
assert(loadfile(arg[1]))()
'''
        result = subprocess.run(
            [lua, "-", PKG_FILE, *args],
            input=prelude + source,
            text=True,
            capture_output=True,
            cwd=ROOT,
            timeout=10,
        )
        assert result.returncode == 0, result.stdout + result.stderr
        return result.stdout

    return run


class TestStatic:
    @pytest.mark.static
    def test_metadata(self, meta, run_lua):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_no_typos(PKG_FILE)
        assert_config_registers_package_name(meta)
        assert meta.name == "nps"
        assert meta.spec == "2"
        assert meta.pkg_type == "package"
        assert meta.programs == ["nps"]
        assert meta.platforms == {"linux": True}
        assert meta.has_xvm_enable
        assert meta.has_installed and meta.has_install
        assert meta.has_config and meta.has_uninstall
        run_lua(r'''
assert(package.homepage == "https://github.com/ehang-io/nps")
assert(package.repo == "https://github.com/ehang-io/nps")
assert(package.docs == "https://ehang-io.github.io/nps/")
assert(package.status == "stable")
assert(#package.licenses == 1 and package.licenses[1] == "GPL-3.0")
assert(#package.maintainers > 0)
assert(#package.categories > 0 and #package.keywords > 0)
assert(#package.archs == 2)
assert(package.archs[1] == "x86_64" and package.archs[2] == "aarch64")
''')

    @pytest.mark.static
    def test_verified_architecture_matrix_and_updater(self, run_lua):
        output = run_lua(r'''
local linux = assert(package.xpm.linux)
local version = assert(linux.latest.ref)
local entry = assert(linux[version])
for platform in pairs(package.xpm) do assert(platform == "linux") end
for arch in pairs(entry.sha256) do
    assert(arch == "x86_64" or arch == "aarch64", arch)
end
local auto = package.extensions.autoupdate
assert(auto.source == "https://github.com/ehang-io/nps/releases")
for mirror in pairs(auto.resources) do assert(mirror == "GLOBAL") end
for platform in pairs(auto.resources.GLOBAL.url) do assert(platform == "linux") end
local urls = auto.resources.GLOBAL.url.linux
for arch in pairs(urls) do assert(arch == "x86_64" or arch == "aarch64") end
for _, arch in ipairs(package.archs) do
    local alias = assert(entry.arch_alias[arch])
    local url = linux.source:gsub("%${version}", version):gsub("%${arch_alias}", alias)
    local update_url = urls[arch]:gsub("%${tag}", "v" .. version)
    assert(update_url == url, "installer/updater resource mismatch: " .. arch)
    print(arch .. "\t" .. version .. "\t" .. alias .. "\t" .. url .. "\t" .. entry.sha256[arch])
end
''')
        rows = [line.split("\t") for line in output.splitlines()]
        assert len(rows) == 2
        assert {row[0] for row in rows} == set(RESOURCES)
        for arch, version, alias, url, checksum in rows:
            expected_alias, expected_checksum = RESOURCES[arch]
            assert version == VERSION
            assert alias == expected_alias
            assert url == (
                f"https://github.com/ehang-io/nps/releases/download/v{VERSION}/"
                f"linux_{alias}_server.tar.gz"
            )
            assert re.fullmatch(r"[0-9a-f]{64}", checksum)
            assert checksum == expected_checksum


class TestIndex:
    @pytest.mark.index
    def test_xim_add(self):
        assert_xim_add_succeeds(PKG_FILE)


HOOK_HARNESS = r'''
local source = arg[3] == "relative" and "." or "/download cache"
local destination = "/isolated packages/nps/0.26.10"
local files = {}
for relative in arg[4]:gmatch("[^\n]+") do files[source .. "/" .. relative] = true end
files[source .. "/web/static/extra.js"] = true
files[source .. "/unrelated.txt"] = true
local moves = {}
local added, removed = 0, 0
pkginfo = {
    install_file = function()
        local archive = "linux_" .. arg[2] .. "_server.tar.gz"
        return arg[3] == "relative" and archive or source .. "/" .. archive
    end,
    install_dir = function() return destination end,
}
os.isfile = function(path) return files[path] == true end
os.mkdir = function(path) assert(path == destination) end
os.mv = function(from, to)
    assert(from == source .. "/nps" or from == source .. "/conf" or from == source .. "/web")
    assert(to == destination .. from:sub(#source + 1))
    moves[#moves + 1] = from
    local relocated = {}
    for path in pairs(files) do
        if path == from or path:sub(1, #from + 1) == from .. "/" then
            relocated[path] = to .. path:sub(#from + 1)
        end
    end
    for old, new in pairs(relocated) do
        files[old] = nil
        if new ~= destination .. "/" .. arg[5] then files[new] = true end
    end
end
-- No command should install/start/stop a host service or listen on a port.
os.exec = function() error("unexpected command execution") end
os.execute = os.exec
os.iorun = os.exec
os.setenv = function() error("unexpected environment mutation") end
os.addenv = os.setenv
io.open = function() error("unexpected user-file access") end
log = { warn = function() end }
xvm = {
    add = function(name, options)
        assert(name == "nps" and options.bindir == destination)
        added = added + 1
    end,
    remove = function(name)
        assert(name == "nps")
        removed = removed + 1
    end,
}
'''


class TestIsolation:
    @pytest.mark.isolation
    def test_isolation_compliance(self, meta):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        assert set(meta.imports) == {
            "xim.libxpkg.pkginfo", "xim.libxpkg.xvm", "xim.libxpkg.log",
        }
        assert not re.search(
            r"\b(?:path\.|core\.|detect\.|is_host\s*\(|raise\s*\(|try\s*\{)|"
            r"\bos\.(?:host|arch|exists|curdir|execv)\s*\(",
            meta.raw_content,
        )

    @pytest.mark.isolation
    @pytest.mark.parametrize("arch", RESOURCES)
    @pytest.mark.parametrize("archive_path", ["relative", "absolute"])
    def test_flat_archive_preserves_runtime_data(self, run_lua, arch, archive_path):
        alias = RESOURCES[arch][0]
        run_lua(HOOK_HARNESS + r'''
assert(not installed())
assert(install() == true)
assert(#moves == 3)
assert(installed())
assert(files[destination .. "/web/static/extra.js"], "web tree was not preserved")
assert(files[source .. "/unrelated.txt"], "unrelated download-cache file moved")
assert(not files[destination .. "/unrelated.txt"])
assert(config() == true and added == 1)
assert(uninstall() == true and removed == 1)
assert(installed(), "payload cleanup belongs to xlings, not host service commands")
''', alias, archive_path, "\n".join(REQUIRED_FILES), "")

    @pytest.mark.isolation
    @pytest.mark.parametrize("missing", REQUIRED_FILES)
    def test_missing_runtime_data_fails_install_and_registration(self, run_lua, missing):
        run_lua(HOOK_HARNESS + r'''
local ok, message = pcall(install)
assert(not ok, "install accepted an absent output file")
assert(tostring(message):find(destination .. "/" .. arg[5], 1, true), tostring(message))
assert(not installed())
assert(not pcall(config), "incomplete server was registered")
assert(added == 0)
''', "amd64", "absolute", "\n".join(REQUIRED_FILES), missing)
