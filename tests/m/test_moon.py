"""moon resources, isolation, and a network-free monorepo task execution."""
import json
import os
from pathlib import Path
import platform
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
from tests.lib.platform_utils import current_platform, under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

RECIPE = Path(__file__).resolve().parents[2] / "pkgs/m/moon.lua"
VERSION = "2.6.8"
NATIVE = pytest.mark.skipif(
    current_platform() not in {"linux", "macosx", "windows"}
    or platform.machine().lower() not in {"x86_64", "amd64", "aarch64", "arm64"}
    or (current_platform() == "windows" and platform.machine().lower() in {"aarch64", "arm64"}),
    reason="No official moon binary for this host",
)


def _lua(script):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua is required to inspect the V2 resource matrix")
    subprocess.run([lua, "-", str(RECIPE)], input=script, text=True, check=True, timeout=10)


def _moon(command, *args, cwd, env):
    suffix = ".exe" if os.name == "nt" else ""
    subos = os.environ.get("XLINGS_TEST_SUBOS", "default")
    shim = Path(xlings_home()) / "subos" / subos / "bin" / (command + suffix)
    result = subprocess.run(
        [str(shim), *args], cwd=cwd, env=env, text=True,
        capture_output=True, timeout=30,
    )
    assert result.returncode == 0, result.stdout + result.stderr
    return result.stdout


@pytest.mark.static
def test_metadata():
    meta = parse_xpkg(str(RECIPE))
    assert_required_fields(meta)
    assert_valid_spec(meta)
    assert meta.spec == "2"
    assert_valid_type(meta)
    assert_no_typos(str(RECIPE))
    assert_config_registers_package_name(meta)
    assert_valid_xvm_node_kinds(meta)


@pytest.mark.static
def test_resource_matrix():
    _lua('''
import = function() end

dofile(arg[1])
local version = "2.6.8"
local auto = package.extensions.autoupdate
assert(auto.source == "https://github.com/moonrepo/moon/releases")
local n = 0
for _, host in ipairs({"linux", "macosx", "windows"}) do
    local p = package.xpm[host]
    assert(p.latest.ref == version)
    assert(p.deps == nil)
    for _, arch in ipairs({"x86_64", "aarch64"}) do
        local hash = p[version].sha256[arch]
        local url = auto.resources.GLOBAL.url[host][arch]
        if host == "windows" and arch == "aarch64" then
            assert(hash == nil and url == nil)
        else
            assert(type(hash) == "string" and #hash == 64 and hash:match("^%x+$"))
            local resolved = p.source:gsub("%${version}", version):gsub("%${arch}", arch)
            assert(resolved == url:gsub("%${tag}", "v" .. version))
            n = n + 1
        end
    end
end
assert(n == 5)
''')


@pytest.mark.isolation
def test_hooks_are_isolated():
    for check in (
        assert_no_exec_xvm, assert_no_bashrc_modification,
        assert_no_direct_path_modification, assert_uses_new_api,
        assert_no_direct_pkg_manager,
    ):
        check(str(RECIPE))
    src = RECIPE.read_text(encoding="utf-8")
    assert set(re.findall(r'import\("([^\"]+)"\)', src)) <= {
        "xim.libxpkg.pkginfo", "xim.libxpkg.xvm", "xim.pkgindex.payload",
    }
    assert not re.search(r'\b(?:path\.|is_host\(|os\.host\(|raise\()', src)


@pytest.mark.index
def test_index_registration():
    assert_xim_add_succeeds(str(RECIPE))


@pytest.mark.lifecycle
@NATIVE
def test_install():
    result = subprocess.run(
        ["xlings", "install", under_test("moon", VERSION), "-y", "--agent"],
        capture_output=True, text=True, timeout=180,
    )
    output = result.stdout + result.stderr
    assert result.returncode == 0 and "[error]" not in output.lower(), output


@pytest.mark.verify
@NATIVE
def test_native_monorepo_task(tmp_path):
    # An explicit system task needs neither a language runtime nor a toolchain download.
    home = tmp_path / "home"
    home.mkdir()
    env = {
        **os.environ, "HOME": str(home), "USERPROFILE": str(home),
        "MOON_TELEMETRY": "0", "MOON_VERSION_CHECK": "0",
    }
    if os.name == "nt":
        # Windows known-folder APIs verify these directories exist. Redirecting
        # USERPROFILE alone leaves an invalid profile for Wasmtime's cache.
        for name, leaf in (("APPDATA", "Roaming"), ("LOCALAPPDATA", "Local")):
            directory = home / "AppData" / leaf
            directory.mkdir(parents=True)
            env[name] = str(directory)
    assert VERSION in _moon("moon", "--version", cwd=tmp_path, env=env)
    assert VERSION in _moon("moonx", "--version", cwd=tmp_path, env=env)
    assert_xvm_registered("moon")
    assert_xvm_registered("moonx")
    _moon("moon", "init", "--minimal", "--yes", cwd=tmp_path, env=env)
    assert (tmp_path / ".moon/workspace.yml").is_file()
    project = tmp_path / "packages/demo"
    project.mkdir(parents=True)
    (project / "moon.yml").write_text(
        "tasks:\n  greet:\n    command: 'echo moon-package-smoke'\n    toolchain: system\n",
        encoding="utf-8",
    )
    tasks = json.loads(_moon("moon", "tasks", "--json", cwd=tmp_path, env=env))
    assert any(task["target"] == "demo:greet" for task in tasks)
    output = _moon("moon", "run", "demo:greet", cwd=tmp_path, env=env)
    assert "moon-package-smoke" in output
