"""Complete Mole application contracts; native smoke probes are non-destructive."""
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
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG_FILE = "pkgs/m/mole.lua"
VERSION = "1.75.0"
NATIVE = pytest.mark.skipif(platform.system() != "Darwin", reason="Mole requires macOS BSD tools")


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


def _shim_path(command):
    subos = os.environ.get("XLINGS_TEST_SUBOS")
    candidates = [subos] if subos else ["current", "default"]
    for name in candidates:
        path = Path(xlings_home()) / "subos" / name / "bin" / command
        if path.exists():
            return path
    return Path(xlings_home()) / "subos" / candidates[0] / "bin" / command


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
    assert meta.programs == ["mole", "mo"]
    assert set(meta.platforms) == {"macosx"}


@pytest.mark.static
def test_resources_and_helper_dependency():
    _run_lua('''
import = function() end
dofile(arg[1])
assert(package.xpm.source == "https://github.com/tw93/Mole/archive/refs/tags/V${version}.tar.gz")
local p = assert(package.xpm.macosx)
assert(p.deps.runtime[1] == "xim:mole-helpers@1")
assert(#p.deps.runtime == 1)
assert(p.latest.ref == "1.75.0")
local entry = assert(p["1.75.0"])
assert(entry.sha256.x86_64 == entry.sha256.aarch64)
assert(#entry.sha256.x86_64 == 64 and entry.sha256.x86_64:match("^%x+$"))
''')


@pytest.mark.static
def test_installed_rejects_incomplete_application():
    """A helper-only install, or loss of any shell module, is not installed."""
    _run_lua('''
import = function() end
dofile(arg[1])
local captured
payload = {
    present = function(files) captured = files; return true end,
}
assert(installed())
local files = captured
pkginfo = { install_dir = function() return "/payload" end }
os.isfile = function() return true end
payload = dofile("libs/payload.lua")
assert(installed())
for _, missing in ipairs(files) do
    os.isfile = function(path) return path ~= "/payload/" .. missing end
    assert(not installed(), "accepted incomplete Mole: " .. missing)
end
''')


@pytest.mark.static
def test_install_consumes_companion_helpers_without_downloading():
    _run_lua('''
import = function() end
dofile(arg[1])
local dir = "/payload"
local helpers_dir = "/store/xim-x-mole-helpers/1.75.0"
local files = {
    [helpers_dir .. "/bin/analyze-go"] = true,
    [helpers_dir .. "/bin/status-go"] = true,
}
local unpacked_opt, chmod_count = nil, 0
pkginfo = {
    install_dir = function() return dir end,
    version = function() return "1.75.0" end,
    dep_install_dir = function(name)
        assert(name == "xim:mole-helpers")
        return helpers_dir
    end,
}
os.isfile = function(p) return files[p] == true end
os.cp = function(src, dst)
    assert(files[src], "missing source helper: " .. src)
    files[dst] = true
end
shell = { exec = function(argv)
    assert(argv[1] == "/bin/chmod" and argv[2] == "+x")
    chmod_count = #argv - 2
end }
payload = {
    unpack = function(opt) unpacked_opt = opt; return true end,
    require = function(list)
        for _, rel in ipairs(list) do
            if rel == "bin/analyze-go" or rel == "bin/status-go" then
                assert(files[dir .. "/" .. rel], "helper not copied: " .. rel)
            end
        end
        return true
    end,
}
assert(install())
assert(unpacked_opt.extracted == "Mole-1.75.0")
assert(files[dir .. "/bin/analyze-go"] and files[dir .. "/bin/status-go"])
assert(chmod_count >= 13)
''')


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
    assert_install_succeeds(under_test("mole", VERSION), timeout=180)


def _payload():
    matches = list((Path(xlings_home()) / "data" / "xpkgs").glob(f"*-x-mole/{VERSION}"))
    assert len(matches) == 1, f"Expected one installed Mole payload, found {matches}"
    return matches[0]


@NATIVE
@pytest.mark.verify
def test_complete_native_payload():
    root = _payload()
    # These consumers distinguish the full application from the helper archives.
    for command in ("clean", "uninstall", "optimize", "analyze", "status", "purge",
                    "installer", "slim", "touchid", "completion", "history"):
        script = root / "bin" / f"{command}.sh"
        assert script.is_file(), f"Missing Mole command: {command}"
        assert os.access(script, os.X_OK)
    for helper in ("analyze-go", "status-go"):
        binary = root / "bin" / helper
        with binary.open("rb") as stream:
            assert stream.read(4) == b"\xcf\xfa\xed\xfe", f"Not a Mach-O helper: {binary}"
        assert os.access(binary, os.X_OK)
    assert (root / "lib/core/common.sh").is_file()
    assert (root / "lib/manage/update.sh").is_file()
    assert (root / "lib/manage/remove.sh").is_file()


@NATIVE
@pytest.mark.verify
@pytest.mark.parametrize("command", ["mole", "mo"])
@pytest.mark.parametrize("flag", ["--version", "--help"])
def test_native_read_only_shims(command, flag, tmp_path):
    shim = _shim_path(command)
    assert shim.exists(), f"Missing {command} shim: {shim}"
    home = tmp_path / "home"
    home.mkdir()
    env = dict(os.environ, HOME=str(home), XDG_CONFIG_HOME=str(home / ".config"),
               XDG_CACHE_HOME=str(home / ".cache"), NO_COLOR="1", TERM="dumb")
    result = subprocess.run([str(shim), flag], cwd=tmp_path, env=env,
                            text=True, capture_output=True, timeout=15)
    output = result.stdout + result.stderr
    assert result.returncode == 0, output
    if flag == "--version":
        assert VERSION in output
    else:
        for command_name in ("clean", "uninstall", "optimize", "analyze", "status"):
            assert command_name in output
