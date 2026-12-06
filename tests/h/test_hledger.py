"""hledger CLI package: isolation, CLI-only payload, and journal reporting."""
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
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG_FILE = "pkgs/h/hledger.lua"
VERSION = "2.0"
REPO = Path(__file__).resolve().parents[2]


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_metadata(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_valid_xvm_node_kinds(meta)
        assert_config_registers_package_name(meta)
        assert_no_typos(PKG_FILE)

    @pytest.mark.static
    @pytest.mark.parametrize("windows", [False, True])
    def test_cli_only_install_and_missing_payload(self, windows):
        lua = shutil.which("lua5.4") or shutil.which("lua")
        if not lua:
            pytest.skip("Lua interpreter required for lifecycle edge cases")
        subprocess.run(
            [lua, "-", str(REPO / PKG_FILE), str(REPO / "libs/payload.lua"),
             "windows" if windows else "posix"],
            input=r'''
import = function() end
local files = {}
local archive = arg[3] == "windows" and "C:\\cache\\hledger-windows-x64.zip"
    or "/cache/hledger-linux-x64.tar.gz"
local exe = arg[3] == "windows" and "hledger.exe" or "hledger"
pkginfo = { install_dir = function() return "/payload" end,
    install_file = function() return archive end,
    name = function() return "hledger" end }
os.getenv = function(key) return key == "OS" and arg[3] == "windows" and "Windows_NT" or nil end
os.isfile = function(path) return files[path] == true end
os.tryrm = function(path)
    for file in pairs(files) do
        if file == path or file:sub(1, #path + 1) == path .. "/" then files[file] = nil end
    end
end
os.mv = function(src, dst)
    assert(files[src], "missing source: " .. src)
    files[dst], files[src] = true, nil
end
fs = { mkdir_p = function() end }
payload = dofile(arg[2])
local missing = false
payload.unpack = function()
    if not missing then files["/payload/" .. exe] = true end
    files["/payload/hledger-ui.exe"] = true
    files["/payload/hledger-web.exe"] = true
end
dofile(arg[1])
assert(not installed())
files["/payload/" .. exe] = true
files["/payload/hledger-ui.exe"] = true
assert(not installed())
if arg[3] ~= "windows" then files["/cache/" .. exe] = true end
assert(install())
assert(installed())
for _, name in ipairs({"hledger-ui", "hledger-web", "hledger-ui.exe", "hledger-web.exe"}) do
    assert(not files["/payload/" .. name])
end
files["/payload/" .. exe] = nil
missing = true
local ok, err = pcall(install)
assert(not ok and tostring(err):find(exe, 1, true))
assert(not installed())
''', text=True, capture_output=True, check=True, timeout=15,
        )


class TestIsolation:
    @pytest.mark.isolation
    def test_subos_compliance(self, meta):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        assert all(name.startswith("xim.libxpkg.") or name == "xim.pkgindex.payload"
                   for name in meta.imports)
        assert not re.search(r"\b(?:path\.|os\.(?:host|arch|exists|curdir)\s*\(|is_host\s*\(|raise\s*\()",
                             meta.raw_content)


class TestIndex:
    @pytest.mark.index
    def test_registration(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test("hledger", os.environ.get("XLINGS_TEST_VERSION", VERSION)))


class TestVerify:
    @pytest.mark.verify
    def test_cli_payload_and_journal_balance(self, tmp_path):
        home = Path(xlings_home())
        subos = os.environ.get("XLINGS_TEST_SUBOS") or (
            "current" if (home / "subos/current/bin").is_dir() else "default"
        )
        exe = "hledger.exe" if os.name == "nt" else "hledger"
        shim = home / "subos" / subos / "bin" / exe
        assert shim.is_file(), f"missing hledger shim: {shim}"
        version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        payloads = list((home / "data/xpkgs").glob(f"*-x-hledger/{version}"))
        assert payloads, "hledger payload directory missing"
        for root in payloads:
            assert (root / exe).is_file()
            assert not any((root / name).exists() for name in (
                "hledger-ui", "hledger-web", "hledger-ui.exe", "hledger-web.exe"))
        proc = subprocess.run([str(shim), "--version"], capture_output=True,
                              text=True, check=True, timeout=20)
        assert f"hledger {version}" in proc.stdout
        journal = tmp_path / "sample.journal"
        journal.write_text("2026-01-01 Opening balance\n"
                           "    assets:cash  100 USD\n"
                           "    equity:opening\n\n"
                           "2026-01-02 Groceries\n"
                           "    expenses:food  25 USD\n"
                           "    assets:cash\n", encoding="utf-8")
        proc = subprocess.run(
            [str(shim), "--no-conf", "-f", str(journal), "balance", "assets:cash", "--no-total"],
            capture_output=True, text=True, check=True, timeout=20,
        )
        assert re.search(r"75\s+USD\s+assets:cash", proc.stdout), proc.stdout
