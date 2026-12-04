"""Complete Mole application contracts; native smoke probes are non-destructive."""
import os
from pathlib import Path
import platform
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
def test_installed_rejects_incomplete_application():
    """A helper-only install, or loss of any shell module, is not installed."""
    lua = shutil.which("lua") or shutil.which("lua5.4")
    if not lua:
        pytest.skip("Lua interpreter unavailable")
    root = Path(__file__).resolve().parents[2]
    result = subprocess.run(
        [lua, "-"], cwd=root, text=True, capture_output=True, timeout=5,
        input=r'''
function import(_) end
dofile("pkgs/m/mole.lua")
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
''',
    )
    assert result.returncode == 0, result.stdout + result.stderr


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
    subos = os.environ.get("XLINGS_TEST_SUBOS", "default")
    shim = Path(xlings_home()) / "subos" / subos / "bin" / command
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
