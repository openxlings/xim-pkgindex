"""Bob installs only its CLI; Neovim management remains an explicit user action."""
import os
from pathlib import Path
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
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

RECIPE = "pkgs/b/bob.lua"
VERSION = os.environ.get("XLINGS_TEST_VERSION", "4.3.0")
SUFFIX = ".exe" if os.name == "nt" else ""


def run_xlings(*args, env=None):
    executable = Path(xlings_home()) / "bin" / ("xlings" + SUFFIX)
    if not executable.is_file():
        executable = shutil.which("xlings" + SUFFIX)
    assert executable, "missing xlings executable"
    return subprocess.run(
        [str(executable), *args, "--agent"], env=env,
        check=True, capture_output=True, text=True, timeout=180,
    )


def bob_environment(home):
    env = os.environ.copy()
    # A routed shim must still find xlings when Bob's user home is isolated.
    env["XLINGS_HOME"] = xlings_home()
    for key in ("HOME", "USERPROFILE", "XDG_CONFIG_HOME", "XDG_DATA_HOME", "APPDATA", "LOCALAPPDATA"):
        directory = home / key.lower()
        directory.mkdir()
        env[key] = str(directory)
    # Bob finds its config through the RoamingAppData known folder on Windows,
    # which none of the redirected directories reaches; name it here instead.
    env["BOB_CONFIG"] = str(home / "xdg_config_home" / "bob" / "config.toml")
    return env


def shim():
    subos = Path(xlings_home()) / "subos"
    active = subos / "current" if (subos / "current").is_dir() else subos / "default"
    executable = active / "bin" / ("bob" + SUFFIX)
    assert executable.is_file(), f"missing Bob shim: {executable}"
    return str(executable)


def run_bob(args, env, timeout=20):
    """Run Bob's routed shim; return its exit code, stdout and stderr."""
    process = subprocess.Popen([shim(), *args], env=env, stdin=subprocess.DEVNULL,
                               stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
    try:
        stdout, stderr = process.communicate(timeout=timeout)
    except subprocess.TimeoutExpired:
        # The shim hosts Bob in a child: a killed shim leaves it holding the
        # pipes, and the wait never ends. Stop the whole tree instead.
        if os.name == "nt":
            subprocess.run(["taskkill", "/PID", str(process.pid), "/T", "/F"],
                           capture_output=True, timeout=10, check=False)
        else:
            process.kill()
        try:
            process.communicate(timeout=10)
        except (OSError, subprocess.TimeoutExpired):
            pass
        pytest.fail(f"bob {' '.join(args)} did not exit within {timeout}s")
    return process.returncode, stdout, stderr


@pytest.mark.static
def test_metadata():
    meta = parse_xpkg(RECIPE)
    assert_required_fields(meta)
    assert_valid_spec(meta)
    assert_valid_type(meta)
    assert_valid_xvm_node_kinds(meta)
    assert_config_registers_package_name(meta)
    assert_no_typos(RECIPE)
    assert meta.spec == "2" and meta.has_xvm_enable
    assert meta.programs == ["bob"]
    assert set(meta.platforms) == {"linux", "macosx", "windows"}


@pytest.mark.isolation
def test_subos_isolation():
    assert_no_bashrc_modification(RECIPE)
    assert_no_direct_path_modification(RECIPE)
    assert_no_direct_pkg_manager(RECIPE)
    assert_no_exec_xvm(RECIPE)
    assert_uses_new_api(RECIPE)


@pytest.mark.index
def test_register():
    run_xlings("config", "--add-xpkg", str(Path(RECIPE).resolve()))


@pytest.mark.lifecycle
def test_install_does_not_initialize_bob_or_neovim(tmp_path):
    env = bob_environment(tmp_path)
    run_xlings("install", under_test("bob", VERSION), "--yes", env=env)
    for key in ("HOME", "USERPROFILE", "XDG_CONFIG_HOME", "XDG_DATA_HOME", "APPDATA", "LOCALAPPDATA"):
        assert not (Path(env[key]) / "bob").exists(), f"install initialized Bob under {key}"
        assert not (Path(env[key]) / "nvim").exists(), f"install initialized Neovim under {key}"
    assert not (Path(env["HOME"]) / ".config" / "bob").exists()
    assert not (Path(env["HOME"]) / ".local" / "share" / "bob").exists()


@pytest.mark.verify
def test_cli_generates_completions_without_neovim(tmp_path):
    env = bob_environment(tmp_path)
    code, stdout, stderr = run_bob(["--version"], env)
    assert code == 0, f"bob --version exited {code}\nstdout: {stdout}\nstderr: {stderr}"
    assert stdout.strip() == f"bob-nvim {VERSION}"
    code, stdout, stderr = run_bob(["complete", "bash"], env)
    assert code == 0, f"bob complete exited {code}\nstdout: {stdout}\nstderr: {stderr}"
    assert "complete " in stdout and "bob" in stdout
    assert "list-remote" in stdout and "rollback" in stdout
    assert not (Path(env["XDG_DATA_HOME"]) / "bob").exists()
