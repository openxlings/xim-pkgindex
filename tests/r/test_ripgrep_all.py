"""Contracts and actual text/archive/database searches for ripgrep-all."""
import io
import os
from pathlib import Path
import re
import shutil
import sqlite3
import subprocess
import tarfile
import zipfile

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

PKG = "ripgrep-all"
PKG_FILE = "pkgs/r/ripgrep-all.lua"
VERSION = "0.10.10"
ROOT = Path(__file__).resolve().parents[2]


def run_lua(script, *args):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter is unavailable")
    return subprocess.run(
        [lua, "-", *map(str, args)], input=script, text=True,
        capture_output=True, cwd=ROOT, check=True,
    ).stdout


class TestStatic:
    @pytest.mark.static
    def test_metadata(self):
        meta = parse_xpkg(PKG_FILE)
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_no_typos(PKG_FILE)
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)
        assert meta.spec == "2"
        assert meta.programs == ["rga", "rga-preproc"]
        assert set(meta.platforms) == {"linux", "macosx"}

    @pytest.mark.static
    @pytest.mark.parametrize("arch", ["x86_64", "aarch64", "unavailable"])
    def test_resources_and_runtime_closure(self, arch):
        run_lua('''
import = function() end
os.arch = arg[2] ~= "unavailable" and function() return arg[2] end or nil
dofile(arg[1])
assert(package.licenses[1] == "AGPL-3.0-or-later")
local auto = package.extensions.autoupdate
assert(auto.source == "https://github.com/phiresky/ripgrep-all/releases")
assert(auto.resources.GLOBAL.required == true)
assert(not auto.resources.CN)
local hashes = {}
for _, plat in ipairs({"linux", "macosx"}) do
    local section = package.xpm[plat]
    assert(section.latest.ref == "0.10.10")
    local version = section[section.latest.ref]
    for _, arch in ipairs({"x86_64", "aarch64"}) do
        local hash = version.sha256[arch]
        assert(#hash == 64 and hash:match("^%x+$") and not hashes[hash])
        hashes[hash] = true
        local url = package.xpm.source.GLOBAL:gsub("%${version}", section.latest.ref)
            :gsub("%${arch_alias}", version.arch_alias[arch])
        local candidate = auto.resources.GLOBAL.url[plat][arch]
            :gsub("%${tag}", "v" .. section.latest.ref)
        assert(url == candidate, url .. " differs from " .. candidate)
    end
    assert(section.deps.runtime[1] == "xim:ripgrep@>=14.0.0")
end
local deps = package.xpm.linux.deps.runtime
if arg[2] == "x86_64" then
    assert(#deps == 1, "static PIE must not install a GNU runtime")
else
    assert(#deps == 3)
    assert(deps[2] == "xim:glibc@>=2.39")
    assert(deps[3] == "xim:gcc-runtime@>=15.1.0")
end
assert(#package.xpm.macosx.deps.runtime == 1)
''', ROOT / PKG_FILE, arch)

    @pytest.mark.static
    def test_payload_install_and_missing_companion(self, tmp_path):
        stem = f"ripgrep_all-v{VERSION}-x86_64-unknown-linux-musl"
        extracted = tmp_path / stem
        extracted.mkdir()
        required = ("rga", "rga-preproc", "LICENSE.md", "README.md")
        for name in required:
            (extracted / name).write_text(name, encoding="utf-8")
        run_lua('''
local root, temp, stem = arg[1], arg[2], arg[3]
local dest = temp .. "/installed"
local function exists(p)
    local f = io.open(p, "rb")
    if not f then return false end
    f:close()
    return true
end
pkginfo = {
    install_file = function() return temp .. "/" .. stem .. ".tar.gz" end,
    install_dir = function() return dest end,
    name = function() return "ripgrep-all" end,
}
fs = { mkdir_p = function(p) assert(p == temp) end }
log = { info = function() end }
import = function(name)
    if name == "xim.pkgindex.payload" then payload = dofile(root .. "/libs/payload.lua") end
end
os.isfile = exists
os.isdir = function(p) return os.rename(p, p) == true end
os.tryrm = function(p) assert(not exists(p), "test destination must start empty") end
os.mv = function(a, b) assert(os.rename(a, b)) end
dofile(root .. "/pkgs/r/ripgrep-all.lua")
assert(not installed())
assert(install())
assert(installed())
for _, name in ipairs({"rga", "rga-preproc", "LICENSE.md", "README.md"}) do
    local p = dest .. "/" .. name
    assert(os.rename(p, p .. ".missing"))
    assert(not installed(), "missing " .. name .. " must invalidate installation")
    assert(os.rename(p .. ".missing", p))
end
local registered, removed = {}, {}
xvm = {
    add = function(name, opt) registered[name] = opt end,
    remove = function(name) removed[name] = true end,
}
assert(config())
assert(registered.rga.bindir == dest)
assert(registered["rga-preproc"].bindir == dest)
assert(registered["ripgrep-all"].type == "group")
assert(uninstall())
for name in pairs(registered) do assert(removed[name], "leaked registration: " .. name) end
''', ROOT, tmp_path, stem)


class TestIsolation:
    @pytest.mark.isolation
    @pytest.mark.parametrize("check", [
        assert_no_exec_xvm, assert_no_bashrc_modification,
        assert_no_direct_path_modification, assert_no_direct_pkg_manager,
        assert_uses_new_api,
    ])
    def test_isolation(self, check):
        check(PKG_FILE)

    @pytest.mark.isolation
    def test_portable_hooks(self):
        source = (ROOT / PKG_FILE).read_text(encoding="utf-8")
        assert set(re.findall(r'import\("([^"]+)"\)', source)) == {
            "xim.libxpkg.pkginfo", "xim.libxpkg.xvm", "xim.pkgindex.payload",
        }
        assert not re.search(r'\b(?:path\.|os\.host\(|is_host\(|raise\()', source)


class TestIndex:
    @pytest.mark.index
    def test_register(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test(PKG), timeout=240)


class TestVerify:
    def run_rga(self, *args):
        bindir = Path(xlings_home()) / "subos" / os.environ.get("XLINGS_TEST_SUBOS", "current") / "bin"
        if not bindir.is_dir():
            bindir = bindir.parent.parent / "default" / "bin"
        for name in ("rga", "rga-preproc", "rg"):
            assert (bindir / name).is_file(), f"Missing shim: {bindir / name}"
        env = os.environ.copy()
        env["PATH"] = str(bindir) + os.pathsep + env.get("PATH", "")
        result = subprocess.run(
            [str(bindir / "rga"), *map(str, args)], env=env,
            capture_output=True, text=True, timeout=30,
        )
        assert result.returncode == 0, result.stdout + result.stderr
        return result.stdout

    @pytest.mark.verify
    def test_version(self):
        assert os.environ.get("XLINGS_TEST_VERSION", VERSION) in self.run_rga("--version")

    @pytest.mark.verify
    def test_text_search(self, tmp_path):
        text = tmp_path / "plain.txt"
        text.write_text("xlings-rga-needle\n", encoding="utf-8")
        assert "xlings-rga-needle" in self.run_rga("--rga-no-cache", "xlings-rga-needle", text)

    @pytest.mark.verify
    def test_nested_archive_without_external_adapters(self, tmp_path):
        inner = io.BytesIO()
        content = b"xlings-nested-needle\n"
        with tarfile.open(fileobj=inner, mode="w:gz") as archive:
            info = tarfile.TarInfo("nested.txt")
            info.size = len(content)
            archive.addfile(info, io.BytesIO(content))
        outer = tmp_path / "outer.zip"
        with zipfile.ZipFile(outer, "w") as archive:
            archive.writestr("inner.tar.gz", inner.getvalue())
        out = self.run_rga(f"--rga-cache-path={tmp_path / 'cache'}", "--rga-adapters=zip,decompress,tar", "xlings-nested-needle", outer)
        assert "nested.txt" in out and "xlings-nested-needle" in out

    @pytest.mark.verify
    def test_sqlite_without_external_adapter(self, tmp_path):
        database = tmp_path / "example.sqlite3"
        with sqlite3.connect(database) as connection:
            connection.execute("CREATE TABLE notes (message TEXT)")
            connection.execute("INSERT INTO notes VALUES ('xlings-database-needle')")
        out = self.run_rga(f"--rga-cache-path={tmp_path / 'cache'}", "--rga-adapters=sqlite", "xlings-database-needle", database)
        assert "xlings-database-needle" in out
