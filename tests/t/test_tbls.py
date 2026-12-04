"""Tests for the tbls package."""
import json
import os
from pathlib import Path
import re
import shutil
import sqlite3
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
from tests.lib.platform_utils import skip_if_not, under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "tbls"
PKG_FILE = "pkgs/t/tbls.lua"
VERSION = "1.97.0"
REPO = Path(__file__).resolve().parents[2]


def _run_lua(script, *args):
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
    def test_platform_architecture_urls_and_hashes(self):
        _run_lua(
            r'''
import = function() end
dofile(arg[1])
assert(package.spec == "2")
assert(package.name == "tbls")
assert(package.xvm_enable == true)
assert(package.programs and #package.programs == 1 and package.programs[1] == "tbls")
local au = assert(package.extensions and package.extensions.autoupdate)
assert(au.source == "https://github.com/k1LoW/tbls/releases")
assert(au.resources and au.resources.GLOBAL and au.resources.GLOBAL.required == true)
local expected = {
    linux = { x86_64 = "amd64", aarch64 = "arm64", ext = "tar.gz" },
    macosx = { x86_64 = "amd64", aarch64 = "arm64", ext = "zip" },
    windows = { x86_64 = "amd64", ext = "zip" },
}
local count = 0
for platform, info in pairs(expected) do
    local p = assert(package.xpm[platform], "missing platform: " .. platform)
    assert(type(p.source) == "string")
    assert(p.latest and p.latest.ref == "1.97.0")
    local entry = assert(p["1.97.0"])
    assert(type(entry.arch_alias) == "table")
    assert(type(entry.sha256) == "table")
    for arch, alias in pairs(info) do
        if arch ~= "ext" then
            assert(entry.arch_alias[arch] == alias, platform .. "/" .. arch)
            local digest = assert(entry.sha256[arch], "missing sha256: " .. platform .. "/" .. arch)
            assert(type(digest) == "string" and #digest == 64 and digest:match("^%x+$"))
            local xpm_url = p.source:gsub("%${version}", "1.97.0"):gsub("%${arch_alias}", alias)
            local auto_url = assert(au.resources.GLOBAL.url[platform][arch])
            local resolved_auto = auto_url:gsub("%${tag}", "v1.97.0"):gsub("%${version}", "1.97.0")
            assert(xpm_url == resolved_auto, "URL mismatch: " .. platform .. "/" .. arch)
            assert(xpm_url:sub(-#info.ext) == info.ext)
            count = count + 1
        end
    end
    for arch in pairs(entry.sha256) do
        assert(info[arch] ~= nil, "unexpected arch: " .. platform .. "/" .. arch)
    end
end
assert(package.xpm.windows["1.97.0"].aarch64 == nil)
assert(count == 5)
''',
            PKG_FILE,
        )

    @pytest.mark.static
    def test_hooks_extract_flat_archives_and_register(self):
        _run_lua(
            r'''
import = function() end
winpath = { native = function(p) return (p:gsub("/", "\\")) end }
payload = assert(loadfile("libs/payload.lua"))()
dofile(arg[1])

local files, dirs, execs, adds, rms = {}, {}, {}, {}, {}
local function clear()
    files, dirs, execs, adds, rms = {}, {}, {}, {}, {}
end
local function mark_payload(dir, ext)
    for _, name in ipairs({"tbls" .. ext, "CHANGELOG.md", "CREDITS", "LICENSE", "README.md"}) do
        files[dir .. "/" .. name] = true
    end
end
os.isfile = function(p) return files[p] == true end
os.isdir = function(p) return dirs[p] == true end
os.tryrm = function(p)
    dirs[p] = nil
    for f in pairs(files) do
        if f == p or f:sub(1, #p + 1) == p .. "/" then files[f] = nil end
    end
end
os.mv = function(src, dst)
    files[src] = nil
    files[dst] = true
end
os.getenv = function(k)
    if k == "SystemRoot" then return "C:\\Windows" end
    return nil
end
fs = { mkdir_p = function(p) dirs[p] = true end }
log = { info = function() end }
xvm = {
    add = function(name, opts) adds[#adds + 1] = {name, opts} end,
    remove = function(name) rms[#rms + 1] = name end,
}

-- Linux flat tar.gz
local archive = "/cache/tbls_v1.97.0_linux_amd64.tar.gz"
local dir = "/xpkgs/tbls/1.97.0"
pkginfo = {
    name = function() return "tbls" end,
    version = function() return "1.97.0" end,
    install_file = function() return archive end,
    install_dir = function() return dir end,
}
os.host = function() return "linux" end
files[archive] = true
system = { exec = function(cmd)
    execs[#execs + 1] = cmd
    if cmd:match("^tar %-xzf") then mark_payload(dir, "") end
end }
assert(not installed())
assert(install())
assert(installed())
assert(execs[1] == 'tar -xzf "/cache/tbls_v1.97.0_linux_amd64.tar.gz" -C "/xpkgs/tbls/1.97.0"')
assert(execs[2] == 'chmod +x "/xpkgs/tbls/1.97.0/tbls"')
assert(config())
assert(#adds == 1 and adds[1][1] == "tbls" and adds[1][2].bindir == dir)
assert(uninstall())
assert(#rms == 1 and rms[1] == "tbls")

-- macOS flat zip extracts with tar -xf and marks the standalone binary executable.
clear()
archive = "/cache/tbls_v1.97.0_darwin_arm64.zip"
dir = "/xpkgs/tbls/1.97.0"
pkginfo.install_file = function() return archive end
pkginfo.install_dir = function() return dir end
os.getenv = function() return nil end
files[archive] = true
system.exec = function(cmd)
    execs[#execs + 1] = cmd
    if cmd:match("^tar %-xf") then mark_payload(dir, "") end
end
assert(not installed())
assert(install())
assert(installed())
assert(execs[1] == 'tar -xf "/cache/tbls_v1.97.0_darwin_arm64.zip" -C "/xpkgs/tbls/1.97.0"')
assert(execs[2] == 'chmod +x "/xpkgs/tbls/1.97.0/tbls"')

-- Windows flat zip uses the payload helper's System32 tar.exe path.
clear()
archive = "C:/cache/tbls_v1.97.0_windows_amd64.zip"
dir = "C:/xpkgs/tbls/1.97.0"
pkginfo.install_file = function() return archive end
pkginfo.install_dir = function() return dir end
os.host = function() return "windows" end
files[archive] = true
system.exec = function(cmd)
    execs[#execs + 1] = cmd
    if cmd:find("tar.exe", 1, true) then mark_payload(dir, ".exe") end
end
assert(not installed())
assert(install())
assert(installed())
assert(#execs == 1)
assert(execs[1] == 'C:\\Windows\\System32\\tar.exe -xf "C:\\cache\\tbls_v1.97.0_windows_amd64.zip" -C "C:\\xpkgs\\tbls\\1.97.0"')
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
        src = Path(PKG_FILE).read_text(encoding="utf-8")
        assert set(re.findall(r'import\("([^"]+)"\)', src)) <= {
            "xim.libxpkg.fs",
            "xim.libxpkg.pkginfo",
            "xim.libxpkg.system",
            "xim.libxpkg.xvm",
            "xim.pkgindex.payload",
        }
        assert not re.search(r"\b(?:path\.|is_host\(|os\.host\(|raise\()", src)


class TestLifecycle:
    @pytest.mark.lifecycle
    @skip_if_not("linux")
    def test_install(self):
        assert_install_succeeds(under_test(PKG), timeout=300)


class TestVerify:
    @staticmethod
    def _binary():
        namespace = under_test(PKG).split(":", 1)[0]
        binary = (
            Path(xlings_home())
            / "data"
            / "xpkgs"
            / f"{namespace}-x-{PKG}"
            / VERSION
            / "tbls"
        )
        assert binary.is_file(), f"tbls payload is missing: {binary}"
        return binary

    @staticmethod
    def _run_tbls(*args, timeout=30):
        return subprocess.run(
            [str(TestVerify._binary()), *map(str, args)],
            capture_output=True,
            text=True,
            timeout=timeout,
            check=True,
        )

    @pytest.mark.verify
    @skip_if_not("linux")
    def test_version(self):
        result = self._run_tbls("version")
        assert result.stdout.strip() == VERSION

    @pytest.mark.verify
    @skip_if_not("linux")
    def test_sqlite_schema_and_documentation(self, tmp_path):
        database = tmp_path / "inventory.sqlite"
        with sqlite3.connect(database) as connection:
            connection.executescript(
                "CREATE TABLE customers (id INTEGER PRIMARY KEY, name TEXT NOT NULL);"
                "CREATE TABLE orders (id INTEGER PRIMARY KEY, customer_id INTEGER, total REAL, "
                "FOREIGN KEY(customer_id) REFERENCES customers(id));"
                "INSERT INTO customers VALUES (1, 'Alice');"
                "INSERT INTO orders VALUES (1, 1, 12.5);"
            )

        schema = self._run_tbls("out", "--dsn", f"sqlite://{database}", "-t", "json")
        result = json.loads(schema.stdout)
        tables = {table["name"]: table for table in result["tables"]}
        assert set(tables) == {"customers", "orders"}
        assert [(col["name"], col["type"]) for col in tables["customers"]["columns"]] == [
            ("id", "INTEGER"),
            ("name", "TEXT"),
        ]
        assert [(col["name"], col["type"]) for col in tables["orders"]["columns"]] == [
            ("id", "INTEGER"),
            ("customer_id", "INTEGER"),
            ("total", "REAL"),
        ]
        assert any(
            constraint["type"] == "FOREIGN KEY"
            for constraint in tables["orders"]["constraints"]
        )

        docs = tmp_path / "docs"
        self._run_tbls(
            "doc",
            f"sqlite://{database}",
            docs,
            "--without-er",
        )
        assert (docs / "customers.md").is_file()
        assert (docs / "orders.md").is_file()
        customers_doc = (docs / "customers.md").read_text(encoding="utf-8")
        orders_doc = (docs / "orders.md").read_text(encoding="utf-8")
        assert "| id | INTEGER |" in customers_doc
        assert "| name | TEXT |" in customers_doc
        assert "| customer_id | INTEGER |" in orders_doc
        assert "| total | REAL |" in orders_doc

    @pytest.mark.verify
    @skip_if_not("linux")
    def test_xvm_registered(self):
        subos = os.environ.get("XLINGS_TEST_SUBOS", "default")
        registry = Path(xlings_home()) / "subos" / subos / ".xlings.json"
        data = json.loads(registry.read_text(encoding="utf-8"))
        node = data["workspace"][PKG]
        assert node["active"].endswith(VERSION)
        assert node["active"] in node["installed"]
