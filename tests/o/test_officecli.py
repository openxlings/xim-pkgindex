"""Tests for the OfficeCLI package."""
import os
from pathlib import Path
import re
import shutil
import subprocess

import pytest

from tests.lib.xpkg_parser import parse_xpkg
from tests.lib.assertions import (
    assert_command_output,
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
    assert_xvm_shim_exists,
)
from tests.lib.platform_utils import skip_if_not, under_test

PKG = "officecli"
PKG_FILE = "pkgs/o/officecli.lua"
VERSION = "1.0.163"
REPO = Path(__file__).resolve().parents[2]


def _run_lua(script, *args):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter is unavailable")
    r = subprocess.run(
        [lua, "-", *args], input=script, text=True, capture_output=True, cwd=REPO
    )
    assert r.returncode == 0, f"Lua failed:\n{r.stderr}\n{r.stdout}"
    return r.stdout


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
    def test_type_and_node_kinds(self, meta):
        assert_valid_type(meta)
        assert_valid_xvm_node_kinds(meta)
        assert_config_registers_package_name(meta)

    @pytest.mark.static
    def test_no_typos(self):
        assert_no_typos(PKG_FILE)

    @pytest.mark.static
    def test_platform_matrix_checksums_and_autoupdate(self):
        _run_lua('''
import = function() end
dofile(arg[1])
assert(package.name == "officecli" and package.spec == "2")
assert(package.programs[1] == "officecli" and package.xvm_enable)
assert(package.extensions.autoupdate.source == "https://github.com/iOfficeAI/OfficeCLI/releases")
local urls = package.extensions.autoupdate.resources.GLOBAL.url
local expected = {
  linux = {x86_64 = "officecli-linux-x64", aarch64 = "officecli-linux-arm64"},
  macosx = {x86_64 = "officecli-mac-x64", aarch64 = "officecli-mac-arm64"},
  windows = {x86_64 = "officecli-win-x64.exe", aarch64 = "officecli-win-arm64.exe"},
}
local seen = {}
for _, platform in ipairs({"linux", "macosx", "windows"}) do
  local p = assert(package.xpm[platform])
  assert(p.latest.ref == "''' + VERSION + '''")
  local entry = assert(p["''' + VERSION + '''"])
  local allowed = expected[platform]
  for arch, filename in pairs(allowed) do
    local hash = assert(entry.sha256[arch])
    assert(#hash == 64 and hash:match("^%x+$"), "invalid checksum for " .. platform .. "/" .. arch)
    assert(not seen[hash], "checksum unexpectedly reused")
    seen[hash] = true
    local alias = entry.arch_alias[arch]
    assert(alias)
    local source = p.source:gsub("%${version}", "''' + VERSION + '''"):gsub("%${arch_alias}", alias)
    assert(source:match("/" .. filename:gsub("[%.%-]", "%%%0") .. "$") ~= nil, source)
    local template = assert(urls[platform][arch])
    assert(template:find("${tag}", 1, true))
    local auto = template:gsub("%${tag}", "v''' + VERSION + '''")
    assert(auto == source, platform .. "/" .. arch .. " updater and install URLs differ")
  end
  for arch in pairs(entry.sha256) do assert(allowed[arch], "unexpected arch " .. arch) end
end
local deps = package.xpm.linux.deps.runtime
assert(#deps == 4 and deps[1] == "xim:glibc@>=2.39" and deps[2] == "xim:gcc-runtime@15.1.0" and deps[3] == "xim:icu@78.3" and deps[4] == "xim:openssl@3.1.5")
assert(package.xpm.macosx.deps == nil and package.xpm.windows.deps == nil)
''', PKG_FILE)

    @pytest.mark.static
    def test_installed_checks_the_executable(self):
        _run_lua('''
import = function() end
dofile(arg[1])
pkginfo = {install_dir = function() return "/xpkgs/officecli/1.0.163" end}
os.isfile = function(p) return p == "/xpkgs/officecli/1.0.163/officecli.exe" end
assert(installed())
os.isfile = function() return false end
assert(not installed())
''', PKG_FILE)

    @pytest.mark.static
    def test_install_moves_raw_executable_and_sets_unix_mode(self):
        _run_lua('''
import = function() end
dofile(arg[1])
local moved, execs = {}, {}
local expected_dir = "/xpkgs/officecli/1.0.163"
pkginfo = {
  install_file = function() return "/cache/officecli-linux-x64" end,
  install_dir = function() return expected_dir end,
}
fs = {mkdir_p = function(dir) assert(dir == expected_dir) end}
os.tryrm = function(dir) assert(dir == expected_dir) end
os.mv = function(src, dest) table.insert(moved, {src, dest}) end
os.isfile = function(path) return path == expected_dir .. "/officecli" or path == expected_dir .. "/officecli.exe" end
system = {exec = function(cmd) table.insert(execs, cmd) end}
assert(install())
assert(#moved == 1 and moved[1][1] == "/cache/officecli-linux-x64" and moved[1][2] == expected_dir .. "/officecli")
assert(#execs == 1 and execs[1]:find("chmod +x", 1, true))

moved, execs = {}, {}
expected_dir = "C:/xpkgs/officecli/1.0.163"
pkginfo.install_file = function() return "C:/cache/officecli-win-arm64.exe" end
os.isfile = function(path) return path == expected_dir .. "/officecli.exe" end
assert(install())
assert(#moved == 1 and moved[1][2] == expected_dir .. "/officecli.exe")
assert(#execs == 0, "Windows installation must not invoke chmod")
''', PKG_FILE)

    @pytest.mark.static
    def test_config_registers_and_uninstall_removes_route(self):
        _run_lua('''
import = function() end
dofile(arg[1])
local adds, removes = {}, {}
pkginfo = {install_dir = function() return "/xpkgs/officecli/1.0.163" end}
xvm = {
  add = function(name, opts) table.insert(adds, {name, opts}) end,
  remove = function(name) table.insert(removes, name) end,
}
assert(config())
assert(#adds == 1 and adds[1][1] == "officecli" and adds[1][2].bindir == "/xpkgs/officecli/1.0.163")
assert(uninstall())
assert(#removes == 1 and removes[1] == "officecli")
''', PKG_FILE)


class TestIndex:
    @pytest.mark.index
    def test_xim_add(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestIsolation:
    @pytest.mark.isolation
    def test_isolation_helpers(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)

    @pytest.mark.isolation
    def test_only_portable_imports_and_no_private_apis(self):
        src = Path(PKG_FILE).read_text(encoding="utf-8")
        assert set(re.findall(r'import\("([^"]+)"\)', src)) <= {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.system", "xim.libxpkg.xvm"
        }
        assert not re.search(r"\b(?:path\.|is_host\(|os\.host\(|raise\()", src)


class TestLifecycle:
    @pytest.mark.lifecycle
    @skip_if_not("linux")
    def test_install(self):
        assert_install_succeeds(under_test(PKG), timeout=240)


class TestVerify:
    @pytest.mark.verify
    @skip_if_not("linux")
    def test_version(self):
        expected = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        assert_command_output("officecli --version", contains=expected)

    @pytest.mark.verify
    @skip_if_not("linux")
    def test_xvm_registered(self):
        assert_xvm_registered(PKG)

    @pytest.mark.verify
    @skip_if_not("linux")
    def test_shim(self):
        assert_xvm_shim_exists(PKG)

    @pytest.mark.verify
    def test_document_round_trip(self, tmp_path):
        exe = shutil.which(PKG)
        assert exe, "officecli must be on PATH after installation"
        document = tmp_path / "officecli-smoke.docx"
        env = {**os.environ, "OFFICECLI_SKIP_UPDATE": "1"}

        def run(*args):
            result = subprocess.run(
                [exe, *map(str, args)], text=True, capture_output=True,
                timeout=60, env=env,
            )
            assert result.returncode == 0, result.stderr + result.stdout
            return result.stdout

        try:
            run("create", document)
            run("add", document, "/body", "--type", "paragraph", "--prop", "text=OfficeCLI package smoke")
            run("close", document)
            assert document.is_file() and document.stat().st_size > 0
            assert "OfficeCLI package smoke" in run("get", document, "/body/p[1]", "--json")
        finally:
            run("close", document)

