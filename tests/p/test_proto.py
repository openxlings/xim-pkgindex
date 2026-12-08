"""proto CLI packaging, isolation, and offline functionality."""
import os
from pathlib import Path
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
from tests.lib.platform_utils import project_root, under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG_FILE = "pkgs/p/proto.lua"
VERSION = "0.64.2"


@pytest.mark.static
def test_metadata():
    meta = parse_xpkg(PKG_FILE)
    for check in (assert_required_fields, assert_valid_spec, assert_valid_type,
                  assert_config_registers_package_name, assert_valid_xvm_node_kinds):
        check(meta)
    assert_no_typos(PKG_FILE)


@pytest.mark.isolation
@pytest.mark.parametrize("check", [
    assert_no_exec_xvm, assert_no_bashrc_modification,
    assert_no_direct_path_modification, assert_uses_new_api,
    assert_no_direct_pkg_manager,
])
def test_isolation(check):
    check(PKG_FILE)


@pytest.mark.static
@pytest.mark.parametrize("platform", ["linux", "macosx", "windows"])
def test_missing_companion_is_not_installed(tmp_path, platform):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter unavailable")
    script = r'''
import = function() end
pkginfo = {
    platform = function() return arg[2] end,
    install_dir = function() return arg[3] end,
}
fs = { is_file = function(p)
    local f = io.open(p, "rb")
    if f then f:close(); return true end
    return false
end }
payload = assert(loadfile("libs/payload.lua"))()
dofile(arg[1])
local ext = arg[2] == "windows" and ".exe" or ""
local function put(name)
    local f = assert(io.open(arg[3] .. "/" .. name, "wb"))
    f:write("payload"); f:close()
end
assert(not installed())
put("proto" .. ext)
put("LICENSE")
assert(not installed(), "accepted a CLI without its required companion")
put("proto-shim" .. ext)
assert(installed())
assert(os.remove(arg[3] .. "/proto-shim" .. ext))
assert(not installed(), "accepted an incomplete installation")
'''
    result = subprocess.run(
        [lua, "-", PKG_FILE, platform, str(tmp_path)], input=script,
        cwd=project_root(), capture_output=True, text=True, timeout=10,
    )
    assert result.returncode == 0, result.stdout + result.stderr


@pytest.mark.index
def test_index_registration():
    assert_xim_add_succeeds(PKG_FILE)


@pytest.mark.lifecycle
def test_install():
    assert_install_succeeds(under_test("proto"), timeout=120)


@pytest.fixture
def run_proto(tmp_path):
    suffix = ".exe" if os.name == "nt" else ""
    base = Path(xlings_home()) / "subos"
    selected = os.environ.get("XLINGS_TEST_SUBOS")
    roots = [base / selected] if selected else [base / "current", base / "default"]
    shim = next((root / "bin" / ("proto" + suffix) for root in roots
                 if (root / "bin" / ("proto" + suffix)).is_file()), None)
    assert shim is not None, "Missing proto xvm shim"
    home = tmp_path / "home"
    home.mkdir()
    env = {**os.environ, "HOME": str(home), "USERPROFILE": str(home),
           "PROTO_HOME": str(tmp_path / "proto-home"),
           "PROTO_AUTO_INSTALL": "false", "PROTO_AUTO_CLEAN": "false"}

    def run(*args):
        result = subprocess.run(
            [str(shim), *args], cwd=tmp_path, env=env,
            capture_output=True, text=True, encoding="utf-8", timeout=30,
        )
        assert result.returncode == 0, result.stdout + result.stderr
        return result.stdout + result.stderr

    return run


@pytest.mark.verify
def test_version_and_help(run_proto):
    expected = os.environ.get("XLINGS_TEST_VERSION", VERSION)
    assert f"proto {expected}" in run_proto("--version")
    help_text = run_proto("--help")
    assert "Usage: proto" in help_text
    assert "completions" in help_text and "install" in help_text


@pytest.mark.verify
def test_offline_bash_completions(run_proto):
    completion = run_proto("completions", "--shell", "bash")
    assert "_proto()" in completion
    assert "complete -F _proto" in completion
    assert "proto__subcmd__install" in completion
