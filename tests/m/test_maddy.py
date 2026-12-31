"""Maddy's official Linux payload; never start a mail server in tests."""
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
from tests.lib.platform_utils import skip_if_not, under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "maddy"
PKG_FILE = "pkgs/m/maddy.lua"
VERSION = "0.9.8"
ROOT = Path(__file__).resolve().parents[2]
FILES = ("maddy", "maddy.conf", "systemd/maddy.service", "systemd/maddy@.service")


def _lua(script, *args):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter is unavailable")
    result = subprocess.run(
        [lua, "-", PKG_FILE, *args], input=script, text=True,
        capture_output=True, cwd=ROOT, timeout=10,
    )
    assert result.returncode == 0, result.stdout + result.stderr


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
        assert meta.spec == "2"
        assert meta.programs == [PKG]
        assert set(meta.platforms) == {"linux"}

    @pytest.mark.static
    def test_official_resources_and_autoupdate(self):
        _lua('''
import = function() end
dofile(arg[1])
assert(package.licenses[1] == "GPL-3.0-or-later")
assert(table.concat(package.archs, ",") == "x86_64,aarch64")
local hashes = {
    x86_64 = "71774e8cf8cd205cb6887c2cfb82933aaf4ab9201da4db62c58f530df179e28c",
    aarch64 = "e0819ef7d2b3d7ee7703a6c3d493f34c89cb613cfdaca5820df868d0842359f1",
}
local auto = package.extensions.autoupdate
assert(auto.source == "https://github.com/foxcpp/maddy/releases")
assert(auto.resources.CN == nil)
assert(package.xpm.linux.latest.ref == arg[2])
assert(package.xpm.linux.deps.build[1] == "xim:7zip@26.06")
for arch, sha in pairs(hashes) do
    assert(package.xpm.linux[arg[2]].sha256[arch] == sha)
    local source = package.xpm.linux.source:gsub("%${version}", arg[2]):gsub("%${arch}", arch)
    local update = auto.resources.GLOBAL.url.linux[arch]:gsub("%${version}", arg[2]):gsub("%${tag}", "v" .. arg[2])
    assert(source == update)
end
''', VERSION)

    @pytest.mark.static
    @pytest.mark.parametrize("arch", ["x86_64", "aarch64"])
    def test_hooks_write_in_the_packages_own_places_and_only_register_program(self, arch):
        _lua('''
import = function() end
payload = assert(loadfile("libs/payload.lua"))()
dofile(arg[1])
local dir, root = "/store/maddy/0.9.8", "maddy-0.9.8-" .. arg[2] .. "-linux-musl"
local archive, work = "/cache/" .. root .. ".tar.zst", dir .. ".unpack"
local files, dirs = {}, {}
local required = {"maddy", "maddy.conf", "systemd/maddy.service", "systemd/maddy@.service"}
local function own(p) assert(p:sub(1, #"/store/maddy/") == "/store/maddy/", "outside the package: " .. p) return p end
pkginfo = {
    name = function() return "maddy" end,
    install_dir = function() return dir end,
    install_file = function() return archive end,
    build_dep = function(name) assert(name == "7zip") return {path = "/deps/7zip"} end,
}
fs = {
    is_file = function(p) return files[p] == true end,
    mkdir = function(p) dirs[own(p)] = true end,
    remove = function(p)
        own(p)
        for _, list in ipairs({files, dirs}) do
            for at in pairs(list) do if at == p or at:sub(1, #p + 1) == p .. "/" then list[at] = nil end end
        end
    end,
    move = function(from, to)
        own(from) own(to)
        assert(dirs[from], "nothing at " .. from)
        dirs[from], dirs[to] = nil, true
        for _, rel in ipairs(required) do files[from .. "/" .. rel], files[to .. "/" .. rel] = nil, true end
    end,
}
local extracts = 0
shell = {exec = function(argv)
    assert(argv[1] == "/deps/7zip/7zz" and argv[2] == "x" and argv[3] == "-y" and argv[6] == "-o" .. work)
    extracts = extracts + 1
    if extracts == 1 then assert(argv[7] == archive) files[work .. "/" .. root .. ".tar"] = true
    else
        assert(extracts == 2 and argv[7] == work .. "/" .. root .. ".tar" and files[argv[7]])
        dirs[work .. "/" .. root] = true
        for _, rel in ipairs(required) do files[work .. "/" .. root .. "/" .. rel] = true end
    end
end}
local added, removed = 0, 0
xvm = {
    add = function(name, opts) assert(name == "maddy" and opts.bindir == dir) added = added + 1 end,
    remove = function(name) assert(name == "maddy") removed = removed + 1 end,
}
assert(not installed())
assert(install() and installed() and extracts == 2)
assert(not dirs[work] and not files[work .. "/" .. root .. ".tar"], "the place it was unpacked in is left")
for _, rel in ipairs(required) do
    files[dir .. "/" .. rel] = nil
    assert(not installed(), "accepted missing " .. rel)
    local ok, err = pcall(payload.require, required)
    assert(not ok and tostring(err):find(rel, 1, true))
    files[dir .. "/" .. rel] = true
end
assert(config() and added == 1)
assert(uninstall() and removed == 1)
''', arch)


class TestIsolation:
    @pytest.mark.isolation
    def test_isolation(self):
        for assertion in (
            assert_no_exec_xvm, assert_no_bashrc_modification,
            assert_no_direct_path_modification, assert_uses_new_api,
            assert_no_direct_pkg_manager,
        ):
            assertion(PKG_FILE)
        source = (ROOT / PKG_FILE).read_text()
        assert set(re.findall(r'import\("([^"]+)"\)', source)) == {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.xvm", "xim.pkgindex.payload", "xim.pkgindex.shell",
        }
        assert not re.search(r'\b(?:path\.|os\.host\(|raise\(|system\.exec\(|os\.exec\()', source)
        assert not re.search(r'\b(?:systemctl|useradd|adduser|chown)\b|/etc/|/var/lib/|/run/', source)


class TestIndex:
    @pytest.mark.index
    def test_registration(self):
        assert_xim_add_succeeds(PKG_FILE)


@skip_if_not("linux")
class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test(PKG, VERSION), timeout=120)


@skip_if_not("linux")
class TestVerify:
    def _shim(self):
        base = Path(xlings_home()) / "subos"
        subos = os.environ.get("XLINGS_TEST_SUBOS", "current")
        if not (base / subos / "bin").is_dir():
            subos = "default"
        shim = base / subos / "bin" / PKG
        assert shim.is_file() and os.access(shim, os.X_OK), f"Missing executable shim: {shim}"
        return shim

    def _run(self, *args):
        result = subprocess.run(
            [str(self._shim()), *args], text=True, capture_output=True, timeout=15,
        )
        assert result.returncode == 0, result.stdout + result.stderr
        return result.stdout + result.stderr

    @pytest.mark.verify
    def test_version_and_help(self):
        # Upstream exposes a version subcommand, not a --version option.
        assert os.environ.get("XLINGS_TEST_VERSION", VERSION) in self._run("version")
        help_text = self._run("--help")
        assert "composable all-in-one mail server" in help_text
        assert "verify-config" in help_text and "hash" in help_text

    @pytest.mark.verify
    def test_offline_password_hash(self):
        # A public test string and minimum valid bcrypt work factor; no config,
        # accounts, listeners, mail storage or network connections are needed.
        output = self._run("hash", "--password", "xpkg-public-test", "--bcrypt-cost", "4")
        assert re.fullmatch(r"bcrypt:\$2[aby]\$04\$[./A-Za-z0-9]{53}\n?", output)

    @pytest.mark.verify
    def test_payload_and_registration(self, monkeypatch):
        if not os.environ.get("XLINGS_TEST_SUBOS"):
            base = Path(xlings_home()) / "subos"
            monkeypatch.setenv("XLINGS_TEST_SUBOS", "current" if (base / "current").is_dir() else "default")
        assert_xvm_registered(PKG)
        self._shim()
        owners = list((Path(xlings_home()) / "data" / "xpkgs").glob("*-x-maddy"))
        assert owners, "No installed maddy payload"
        expected = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        payloads = [owner / expected for owner in owners]
        assert any(all((payload / rel).is_file() for rel in FILES) for payload in payloads)
