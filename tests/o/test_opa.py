"""OPA's official binary matrix, standalone payload landing and isolation."""
import json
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
    assert_valid_xvm_node_kinds,
    assert_xim_add_succeeds,
    assert_xvm_registered,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG_FILE = "pkgs/o/opa.lua"
ROOT = Path(__file__).resolve().parents[2]


def run_lua(script, *args):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter is unavailable")
    subprocess.run(
        [lua, "-", str(ROOT / PKG_FILE), *map(str, args)],
        input=script, text=True, check=True, capture_output=True,
    )


@pytest.mark.static
def test_package_metadata():
    meta = parse_xpkg(PKG_FILE)
    assert_required_fields(meta)
    assert_valid_spec(meta)
    assert_valid_type(meta)
    assert_no_typos(PKG_FILE)
    assert_valid_xvm_node_kinds(meta)
    assert_config_registers_package_name(meta)
    assert meta.spec == "2"
    assert meta.programs == ["opa"]
    assert set(meta.platforms) == {"linux", "macosx", "windows"}


@pytest.mark.static
def test_resource_matrix_and_updater_agree():
    """Every advertised architecture resolves to the same official updater asset."""
    run_lua('''
import = function() end
assert(loadfile(arg[1]))()
local expected = {
    linux = {x86_64 = "opa_linux_amd64", aarch64 = "opa_linux_arm64"},
    macosx = {x86_64 = "opa_darwin_amd64", aarch64 = "opa_darwin_arm64"},
    windows = {x86_64 = "opa_windows_amd64.exe"},
}
local auto = package.extensions.autoupdate
assert(auto.source == package.repo .. "/releases")
for platform, assets in pairs(expected) do
    local p = package.xpm[platform]
    local version = p.latest.ref
    local entry = assert(p[version])
    for arch, asset in pairs(assets) do
        local hash = assert(entry.sha256[arch])
        assert(#hash == 64 and hash:match("^%x+$"))
        local url = p.source:gsub("%${version}", version)
            :gsub("%${arch_alias}", entry.arch_alias[arch])
        assert(url == package.repo .. "/releases/download/v" .. version .. "/" .. asset)
        assert(auto.resources.GLOBAL.url[platform][arch]:gsub("%${tag}", "v" .. version) == url)
    end
    for arch in pairs(entry.sha256) do assert(assets[arch], "unsupported architecture") end
    for arch in pairs(auto.resources.GLOBAL.url[platform]) do assert(assets[arch]) end
end
assert(package.xpm.windows[package.xpm.windows.latest.ref].sha256.aarch64 == nil)
''')


@pytest.mark.static
@pytest.mark.parametrize("asset,command", [
    ("opa_linux_amd64", "opa"),
    ("opa_linux_arm64", "opa"),
    ("opa_darwin_amd64", "opa"),
    ("opa_darwin_arm64", "opa"),
    ("opa_windows_amd64.exe", "opa.exe"),
])
def test_standalone_binary_lands_under_command_name(tmp_path, asset, command):
    """Landing must preserve bytes and make Unix payloads executable, even in quoted paths."""
    source = tmp_path / asset
    source.write_bytes(b"official-payload-layout\x00\xff")
    target_dir = tmp_path / "install space's"
    run_lua('''
import = function() end
local function quote(s) return "'" .. s:gsub("'", "'\\\\''") .. "'" end
local source, dir = arg[2], arg[3]
pkginfo = {install_file = function() return source end, install_dir = function() return dir end}
os.mkdir = function(p) assert(os.execute("mkdir -p " .. quote(p))) end
os.cp = function(a, b) assert(os.execute("cp " .. quote(a) .. " " .. quote(b))) end
os.isfile = function(p)
    local f = io.open(p, "rb")
    if f then f:close(); return true end
    return false
end
system = {exec = function(cmd) assert(os.execute(cmd)) end}
xvm = {
    add = function(name, opts) assert(name == "opa" and opts.bindir == dir) end,
    remove = function(name) assert(name == "opa") end,
}
assert(loadfile(arg[1]))()
assert(install())
assert(config())
assert(uninstall())
''', source, target_dir)
    target = target_dir / command
    assert target.read_bytes() == source.read_bytes()
    if command == "opa":
        assert target.stat().st_mode & 0o111


@pytest.mark.isolation
def test_hooks_only_install_and_register_cli():
    assert_no_exec_xvm(PKG_FILE)
    assert_no_bashrc_modification(PKG_FILE)
    assert_no_direct_path_modification(PKG_FILE)
    assert_no_direct_pkg_manager(PKG_FILE)
    assert_uses_new_api(PKG_FILE)
    source = (ROOT / PKG_FILE).read_text()
    assert set(re.findall(r'import\("([^"]+)"\)', source)) <= {
        "xim.libxpkg.pkginfo", "xim.libxpkg.system", "xim.libxpkg.xvm",
    }
    assert not re.search(r'\b(?:path\.|os\.host\(|is_host\(|raise\(|core\.)', source)


@pytest.mark.index
def test_register_recipe():
    assert_xim_add_succeeds(PKG_FILE)


@pytest.mark.lifecycle
def test_install():
    subprocess.run(["xlings", "install", under_test("opa"), "-y"], check=True, timeout=180)


@pytest.mark.verify
def test_xvm_registers_and_routes_opa():
    """The registered SubOS command must invoke the installed CLI through its shim."""
    assert_xvm_registered("opa")
    subos = __import__("os").environ.get("XLINGS_TEST_SUBOS", "default")
    command = Path(xlings_home()) / "subos" / subos / "bin" / (
        "opa.exe" if __import__("os").name == "nt" else "opa"
    )
    assert command.is_file(), f"xvm shim missing: {command}"
    result = subprocess.run(
        [str(command), "version"], check=True, text=True,
        capture_output=True, timeout=15,
    )
    assert "Version: 1.23.0" in result.stdout

@pytest.mark.verify
def test_evaluate_policy(tmp_path):
    """Exercise real Rego authorization without starting a server or writing host config."""
    exe = Path(xlings_home()) / "subos" / "current" / "bin" / (
        "opa.exe" if __import__("os").name == "nt" else "opa"
    )
    policy = tmp_path / "authz.rego"
    policy.write_text('package authz\ndefault allow := false\nallow if { input.role == "admin" }\n')
    data = tmp_path / "input.json"
    for role, expected in [("admin", True), ("guest", False)]:
        data.write_text(json.dumps({"role": role}))
        result = subprocess.run(
            [str(exe), "eval", "--format=json", "--data", str(policy),
             "--input", str(data), "data.authz.allow"],
            check=True, text=True, capture_output=True, timeout=15,
        )
        assert json.loads(result.stdout)["result"][0]["expressions"][0]["value"] is expected
