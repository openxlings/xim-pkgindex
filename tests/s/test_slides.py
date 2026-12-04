"""Tests for the slides package recipe."""
import os
from pathlib import Path
import re
import shutil
import subprocess
import tarfile

import pytest

from tests.lib.assertions import (
    assert_command_output,
    assert_config_registers_package_name,
    assert_install_succeeds,
    assert_no_bashrc_modification,
    assert_no_direct_path_modification,
    assert_no_direct_pkg_manager,
    assert_no_exec_xvm,
    assert_required_fields,
    assert_uses_new_api,
    assert_valid_spec,
    assert_valid_type,
    assert_valid_xvm_node_kinds,
    assert_xim_add_succeeds,
    assert_xvm_registered,
    assert_xvm_shim_exists,
)
from tests.lib.platform_utils import skip_if_not, under_test
from tests.lib.xpkg_parser import parse_xpkg

PKG = "slides"
PKG_FILE = "pkgs/s/slides.lua"
VERSION = "0.9.0"
REPO = Path(__file__).resolve().parents[2]


def _run_lua(script, *args):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter unavailable")
    return subprocess.run(
        [lua, "-", *map(str, args)],
        input=script,
        cwd=REPO,
        text=True,
        capture_output=True,
        check=True,
        timeout=20,
    ).stdout


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_metadata_and_platforms(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)
        assert meta.spec == "2"
        assert meta.name == PKG
        assert meta.programs == [PKG]
        assert set(meta.platforms) == {"linux", "macosx"}

    @pytest.mark.static
    def test_resources_and_autoupdate_match_official_release(self):
        _run_lua(
            '''
import = function() end
dofile(arg[1])
assert(package.xpm.linux.latest.ref == "0.9.0")
assert(package.xpm.macosx.latest.ref == "0.9.0")
assert(package.xpm.windows == nil, "slides has no Windows release asset")
assert(package.archs[1] == "x86_64" and package.archs[2] == "aarch64")
local expected = {
    linux = {
        x86_64 = {"amd64", "3ceccd36310d6f9e0db4983acff5248c7a03d168c6ff7d90dee89448d9083235"},
        aarch64 = {"arm64", "00a84b2ccd12554bd27983ba46dbdab3542d4af6e4858e1929c7f93785880768"},
    },
    macosx = {
        x86_64 = {"amd64", "033467b54bc3b1630b2e95bbfb7c0d168e162255e1c343df72744bc95369547c"},
        aarch64 = {"arm64", "fdbecb4f6066dfed2c5ab076ccaf692a4cd7bb4bb6db31a77a7cb81f0eb6ab32"},
    },
}
local au = assert(package.extensions.autoupdate)
assert(au.source == "https://github.com/maaslalani/slides/releases")
local global = assert(au.resources.GLOBAL)
assert(global.required == true)
for platform, arches in pairs(expected) do
    local section = package.xpm[platform]
    local update = global.url[platform]
    for arch, values in pairs(arches) do
        local alias, hash = values[1], values[2]
        assert(section["0.9.0"].arch_alias[arch] == alias)
        assert(section["0.9.0"].sha256[arch] == hash)
        assert(#hash == 64 and hash:match("^%x+$"))
        local os_name = platform == "macosx" and "darwin" or "linux"
        local asset = "slides_0.9.0_" .. os_name .. "_" .. alias .. ".tar.gz"
        local url = "https://github.com/maaslalani/slides/releases/download/v0.9.0/" .. asset
        assert(section.source:gsub("%${version}", "0.9.0"):gsub("%${arch_alias}", alias) == url)
        assert(update[arch]:gsub("%${tag}", "v0.9.0"):gsub("%${version}", "0.9.0") == url)
    end
end
''',
            PKG_FILE,
        )

    @pytest.mark.static
    def test_installed_checks_for_binary(self):
        _run_lua(
            '''
import = function() end
dofile(arg[1])
pkginfo = { install_dir = function() return "/pkg" end }
payload = { present = function(files)
    assert(#files == 1 and files[1] == "slides")
    return os.isfile("/pkg/slides")
end }
os.isfile = function(path) return path == "/pkg/slides" and exists end
exists = false
assert(not installed())
exists = true
assert(installed())
''',
            PKG_FILE,
        )

    @pytest.mark.static
    @pytest.mark.skipif(os.name == "nt", reason="the hook invokes POSIX tar and chmod")
    @pytest.mark.parametrize("source", ["preextracted", "archive"])
    def test_install_payload(self, tmp_path, source):
        cache = tmp_path / "slides download cache"
        cache.mkdir()
        binary = cache / "slides"
        binary.write_text("#!/bin/sh\necho slides-test-ok\n", encoding="utf-8")
        archive = cache / "slides_0.9.0_linux_amd64.tar.gz"
        if source == "archive":
            with tarfile.open(archive, "w:gz") as tar:
                tar.add(binary, arcname="slides")
            binary.unlink()
        else:
            archive = cache / "missing-archive.tar.gz"

        destination = tmp_path / "slides installed payload"
        _run_lua(
            '''
import = function() end
dofile(arg[1])
local archive, destination = arg[2], arg[3]
local function shell_quote(value) return string.format("%q", value) end
os.isfile = function(path)
    local f = io.open(path, "rb")
    if not f then return false end
    f:close()
    return true
end
os.tryrm = function(path)
    local ok, _, code = os.execute("rm -rf " .. shell_quote(path))
    assert(ok == true or code == 0)
end
os.mv = function(src, dst) assert(os.rename(src, dst), src .. " -> " .. dst) end
fs = { mkdir_p = function(path)
    local ok, _, code = os.execute("mkdir -p " .. shell_quote(path))
    assert(ok == true or code == 0)
end }
system = { exec = function(command)
    local ok, _, code = os.execute(command)
    assert(ok == true or code == 0, command)
end }
pkginfo = {
    install_file = function() return archive end,
    install_dir = function() return destination end,
}
payload = {
    present = function(files)
        for _, name in ipairs(files) do
            if not os.isfile(destination .. "/" .. name) then return false end
        end
        return true
    end,
    require = function(files)
        assert(payload.present(files), "installed binary missing")
        return true
    end,
}
assert(not installed())
assert(install())
assert(installed())
''',
            PKG_FILE,
            archive,
            destination,
        )
        proc = subprocess.run(
            [str(destination / "slides")], capture_output=True, text=True, timeout=5
        )
        assert proc.returncode == 0
        assert proc.stdout.strip() == "slides-test-ok"

    @pytest.mark.static
    def test_config_and_uninstall(self):
        _run_lua(
            '''
import = function() end
dofile(arg[1])
local additions, removals = {}, {}
pkginfo = { install_dir = function() return "/xpkgs/slides/0.9.0" end }
xvm = {
    add = function(name, options) additions[#additions + 1] = {name, options} end,
    remove = function(name) removals[#removals + 1] = name end,
}
assert(config())
assert(#additions == 1 and additions[1][1] == "slides")
assert(additions[1][2].bindir == "/xpkgs/slides/0.9.0")
assert(uninstall())
assert(#removals == 1 and removals[1] == "slides")
''',
            PKG_FILE,
        )

    @pytest.mark.static
    def test_no_typos(self):
        from tests.lib.assertions import assert_no_typos

        assert_no_typos(PKG_FILE)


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
    def test_new_api_and_portable_lua(self, meta):
        assert_uses_new_api(PKG_FILE)
        src = Path(PKG_FILE).read_text(encoding="utf-8")
        assert set(meta.imports) <= {
            "xim.libxpkg.fs",
            "xim.libxpkg.pkginfo",
            "xim.libxpkg.system",
            "xim.libxpkg.xvm",
            "xim.pkgindex.payload",
        }
        assert not re.search(r"\b(?:path\.|is_host\(|os\.host\(|raise\()", src)

    @pytest.mark.isolation
    def test_no_direct_host_package_manager(self):
        assert_no_direct_pkg_manager(PKG_FILE)


@skip_if_not("linux")
class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test(PKG), timeout=120)


@skip_if_not("linux")
class TestVerify:
    @pytest.mark.verify
    def test_help_is_noninteractive(self):
        assert_command_output("slides --help", contains="Start an SSH server")

    @pytest.mark.verify
    def test_xvm_registered(self):
        assert_xvm_registered(PKG)

    @pytest.mark.verify
    def test_xvm_shim_exists(self):
        assert_xvm_shim_exists(PKG)
