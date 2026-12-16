"""Companion helper binaries (analyze-go, status-go) for Mole."""
import os
from pathlib import Path
import platform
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
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG_FILE = "pkgs/m/mole-helpers.lua"
VERSION = "1.75.0"
NATIVE = pytest.mark.skipif(platform.system() != "Darwin", reason="Mole helpers target macOS")


def _run_lua(script, *args):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter unavailable")
    root = Path(__file__).resolve().parents[2]
    result = subprocess.run(
        [lua, "-", PKG_FILE, *args], cwd=root, text=True,
        capture_output=True, timeout=15, input=script,
    )
    assert result.returncode == 0, result.stdout + result.stderr


@pytest.mark.static
def test_metadata():
    meta = parse_xpkg(PKG_FILE)
    assert_required_fields(meta)
    assert_valid_spec(meta)
    assert_valid_type(meta)
    assert_valid_xvm_node_kinds(meta)
    assert_config_registers_package_name(meta)
    assert_no_typos(PKG_FILE)
    assert meta.spec == "2"
    assert meta.programs == []
    assert set(meta.platforms) == {"macosx"}
    assert "xvm.add(package.name, { type = \"group\" })" in meta.raw_content


@pytest.mark.static
def test_resources_and_installed_contract():
    _run_lua('''
import = function() end
dofile(arg[1])
local p = assert(package.xpm.macosx)
assert(p.latest.ref == "1.75.0")
local entry = assert(p["1.75.0"])
assert(package.xpm.source:match("binaries%-darwin%-%${arch_alias}%.tar%.gz$"))
for _, arch in ipairs({ "x86_64", "aarch64" }) do
    local hash = assert(entry.sha256[arch])
    assert(#hash == 64 and hash:match("^%x+$"))
end
pkginfo = { install_dir = function() return "/payload" end }
os.isfile = function() return true end
payload = dofile("libs/payload.lua")
assert(installed())
for _, missing in ipairs({ "bin/analyze-go", "bin/status-go" }) do
    os.isfile = function(path) return path ~= "/payload/" .. missing end
    assert(not installed(), "accepted incomplete helpers: " .. missing)
end
''')


@pytest.mark.static
@pytest.mark.parametrize("arch_alias", ["amd64", "arm64"])
def test_install_unpacks_and_normalizes_without_downloading(arch_alias):
    _run_lua('''
import = function() end
dofile(arg[1])
local arch_alias = arg[2]
local dir = "/payload"
local archive = "/cache/binaries-darwin-" .. arch_alias .. ".tar.gz"
local files = { [archive] = true }
local chmod_targets = {}
pkginfo = {
    install_file = function() return archive end,
    install_dir = function() return dir end,
    version = function() return "1.75.0" end,
}
fs = { mkdir_p = function() end }
os.isfile = function(p) return files[p] == true end
os.tryrm = function(p) files[p] = nil end
os.mv = function(a, b) assert(files[a]); files[b] = files[a]; files[a] = nil end
shell = { exec = function(argv)
    if argv[1] == "/usr/bin/tar" then
        assert(argv[2] == "-xzf" and argv[3] == archive and argv[4] == "-C" and argv[5] == dir .. "/bin")
        files[dir .. "/bin/analyze-darwin-" .. arch_alias] = true
        files[dir .. "/bin/status-darwin-" .. arch_alias] = true
    elseif argv[1] == "/bin/chmod" then
        assert(argv[2] == "+x")
        for i = 3, #argv do chmod_targets[argv[i]] = true end
    else
        error("unexpected command: " .. tostring(argv[1]))
    end
end }
payload = dofile("libs/payload.lua")
assert(install())
assert(installed())
assert(chmod_targets[dir .. "/bin/analyze-go"] and chmod_targets[dir .. "/bin/status-go"])
''', arch_alias)


@pytest.mark.isolation
@pytest.mark.parametrize("assertion", [
    assert_no_exec_xvm,
    assert_no_bashrc_modification,
    assert_no_direct_path_modification,
    assert_no_direct_pkg_manager,
    assert_uses_new_api,
])
def test_isolation(assertion):
    assertion(PKG_FILE)


@pytest.mark.isolation
def test_no_curl_or_private_api():
    source = (Path(__file__).resolve().parents[2] / PKG_FILE).read_text()
    imports = re.findall(r'import\("([^"]+)"\)', source)
    assert all(x.startswith("xim.libxpkg.") or x.startswith("xim.pkgindex.") for x in imports)
    assert not re.search(r'\b(?:path\.|os\.host\(|os\.arch\(|raise\(|curl\b)', source)


@pytest.mark.index
def test_index_registration():
    assert_xim_add_succeeds(PKG_FILE)


@NATIVE
@pytest.mark.lifecycle
def test_install():
    assert_install_succeeds(under_test("mole-helpers", VERSION), timeout=180)


@NATIVE
@pytest.mark.verify
def test_helpers_payload_and_group_node():
    assert_xvm_registered("mole-helpers")
    matches = list((Path(xlings_home()) / "data" / "xpkgs").glob(f"*-x-mole-helpers/{VERSION}"))
    assert len(matches) == 1, f"Expected one installed mole-helpers payload, found {matches}"
    root = matches[0]
    for helper in ("analyze-go", "status-go"):
        binary = root / "bin" / helper
        with binary.open("rb") as stream:
            assert stream.read(4) == b"\xcf\xfa\xed\xfe", f"Not a Mach-O helper: {binary}"
        assert os.access(binary, os.X_OK)
