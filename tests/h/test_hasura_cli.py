"""Hasura CLI assets/hooks and server-free project initialization."""
import os
from pathlib import Path
import re
import shutil
import subprocess

import pytest

from tests.lib.assertions import (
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

PKG = "hasura-cli"
PKG_FILE = "pkgs/h/hasura-cli.lua"
VERSION = "2.51.9"
ROOT = Path(__file__).resolve().parents[2]


def _lua(script, *args):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua is required for recipe hook regression tests")
    return subprocess.run(
        [lua, "-", str(ROOT / PKG_FILE), *args], input=script,
        text=True, capture_output=True, check=True, timeout=15,
    ).stdout


@pytest.mark.static
def test_metadata_and_cli_asset_matrix():
    meta = parse_xpkg(PKG_FILE)
    for check in (assert_required_fields, assert_valid_spec, assert_valid_type,
                  assert_valid_xvm_node_kinds):
        check(meta)
    assert_no_typos(PKG_FILE)
    _lua(r'''
import = function() end
dofile(arg[1])
assert(package.spec == "2" and package.name == "hasura-cli")
assert(package.licenses[1] == "Apache-2.0")
assert(package.xvm_enable and #package.programs == 1 and package.programs[1] == "hasura")
assert(#package.archs == 2 and package.archs[1] == "x86_64" and package.archs[2] == "aarch64")
assert(package.ci.mirror and not package.ci.update)
local auto = package.extensions.autoupdate
assert(auto.source == "https://github.com/hasura/graphql-engine/releases")
assert(auto.tag == "v${version}")
assert(auto.resources.GLOBAL.required and not auto.resources.CN)
local count = 0
for platform, upstream in pairs({linux="linux", macosx="darwin", windows="windows"}) do
    local section = assert(package.xpm[platform])
    assert(section.latest.ref == "2.51.9" and not section.deps)
    local version = section[section.latest.ref]
    local suffix = platform == "windows" and ".exe" or ""
    local prefix = "https://github.com/hasura/graphql-engine/releases/download/"
    assert(section.source == prefix .. "v${version}/cli-hasura-" .. upstream .. "-${arch_alias}" .. suffix)
    for arch, alias in pairs({x86_64="amd64", aarch64="arm64"}) do
        if platform == "windows" and arch == "aarch64" then
            assert(not version.sha256[arch] and not version.arch_alias[arch])
            assert(not auto.resources.GLOBAL.url[platform][arch])
        else
            assert(version.arch_alias[arch] == alias)
            local hash = assert(version.sha256[arch])
            assert(#hash == 64 and not hash:find("[^0-9a-f]"))
            assert(auto.resources.GLOBAL.url[platform][arch] == prefix .. "${tag}/cli-hasura-" .. upstream .. "-" .. alias .. suffix)
            count = count + 1
        end
    end
end
assert(count == 5)
''')


@pytest.mark.static
@pytest.mark.parametrize("windows", [False, True])
def test_raw_executable_hooks_and_missing_payload(windows):
    _lua(r'''
local windows = arg[2] == "true"
local files, commands, adds, removes = {}, {}, {}, {}
import = function() end
os.getenv = function(key) if key == "OS" and windows then return "Windows_NT" end end
os.isfile = function(path) return files[path] == true end
os.cp = function(src, dst) assert(files[src]); files[dst] = true end
fs = {mkdir_p=function(dir) assert(dir == "/install/hasura-cli") end}
pkginfo = {
    install_dir=function() return "/install/hasura-cli" end,
    install_file=function() return windows and "/cache/cli-hasura-windows-amd64.exe" or "/cache/cli-hasura-linux-amd64" end,
}
shell = {exec=function(argv) commands[#commands+1] = argv end}
xvm = {add=function(name, opt) adds[name] = opt.bindir end, remove=function(name) removes[name] = true end}
local exe = windows and "hasura.exe" or "hasura"
local function present(list)
    assert(#list == 1 and list[1] == exe)
    return files["/install/hasura-cli/" .. exe] == true
end
payload = {present=present, require=function(list) assert(present(list)) end}
dofile(arg[1])
assert(not installed())
local ok, err = pcall(install)
assert(not ok and err:match("executable payload missing"))
files[pkginfo.install_file()] = true
assert(install() and installed())
assert(files[pkginfo.install_file()])
assert(#commands == (windows and 0 or 1))
if not windows then
    assert(commands[1][1] == "chmod" and commands[1][2] == "+x")
    assert(commands[1][3] == "/install/hasura-cli/hasura")
end
assert(config() and adds.hasura == "/install/hasura-cli" and not adds["hasura-cli"])
assert(uninstall() and removes.hasura)
files["/install/hasura-cli/" .. exe] = nil
assert(not installed())
''', str(windows).lower())


@pytest.mark.isolation
@pytest.mark.parametrize("check", [
    assert_no_exec_xvm, assert_no_bashrc_modification,
    assert_no_direct_path_modification, assert_no_direct_pkg_manager,
    assert_uses_new_api,
])
def test_isolation(check):
    check(PKG_FILE)


@pytest.mark.isolation
def test_supported_apis_and_no_cli_execution():
    src = (ROOT / PKG_FILE).read_text()
    assert set(re.findall(r'import\("([^"]+)"\)', src)) <= {
        "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.xvm",
        "xim.pkgindex.payload", "xim.pkgindex.shell",
    }
    assert not re.search(r"\b(?:path\.|is_host\(|os\.(?:host|arch|exists|curdir|exec)\(|raise\()", src)
    assert src.count("shell.exec(") == 1
    assert 'shell.exec({ "chmod", "+x", target })' in src


@pytest.mark.index
def test_register():
    assert_xim_add_succeeds(PKG_FILE)


@pytest.mark.lifecycle
def test_install():
    suffix = ".exe" if os.name == "nt" else ""
    candidate = Path(xlings_home()) / "bin" / ("xlings" + suffix)
    executable = str(candidate) if candidate.is_file() else shutil.which("xlings" + suffix)
    assert executable, "xlings executable missing"
    env = os.environ.copy()
    env["XLINGS_HOME"] = xlings_home()
    subos = Path(xlings_home()) / "subos" / os.environ.get("XLINGS_TEST_SUBOS", "default")
    env["XLINGS_BIN"] = str(subos / "bin")
    env["XLINGS_SUBOS_LIB"] = str(subos / "lib")
    result = subprocess.run([executable, "install", under_test(PKG), "-y"],
                            capture_output=True, text=True, timeout=180, env=env)
    output = result.stdout + result.stderr
    assert result.returncode == 0 and "installed" in output.lower(), output[-1500:]


def _shim():
    subos = Path(xlings_home()) / "subos"
    for name in dict.fromkeys((os.environ.get("XLINGS_TEST_SUBOS", "current"), "default")):
        shim = subos / name / "bin" / ("hasura.exe" if os.name == "nt" else "hasura")
        if shim.is_file():
            return str(shim)
    pytest.fail(f"Missing hasura shim under {subos}")


def _run_cli(tmp_path, *args):
    home = tmp_path / "home"
    home.mkdir(exist_ok=True)
    env = {key: value for key, value in os.environ.items() if not key.startswith("HASURA_GRAPHQL_")}
    env.update({
        "HOME": str(home), "USERPROFILE": str(home),
        "XDG_CONFIG_HOME": str(home / "config"), "XDG_CACHE_HOME": str(home / "cache"),
        # Upstream cli/global_config.go reads these via the HASURA_GRAPHQL prefix.
        "HASURA_GRAPHQL_ENABLE_TELEMETRY": "false",
        "HASURA_GRAPHQL_SHOW_UPDATE_NOTIFICATION": "false",
    })
    return subprocess.run([_shim(), "--skip-update-check", "--log-level", "DEBUG", *args],
                          cwd=tmp_path, env=env, capture_output=True, text=True,
                          check=True, timeout=15)


@pytest.mark.verify
def test_version_without_telemetry_or_update_checks(tmp_path):
    result = _run_cli(tmp_path, "version")
    output = result.stdout + result.stderr
    assert "v" + os.environ.get("XLINGS_TEST_VERSION", VERSION).removeprefix("v") in output
    assert "enableTelemetry: false" in output
    assert "showUpdateNotification: false" in output
    assert "telemetry: disabled, not beaming any data" in output
    assert not (tmp_path / "home" / ".hasura" / "last_update_check_at").exists()


@pytest.mark.verify
def test_initialize_config_v3_project_without_server(tmp_path):
    result = _run_cli(tmp_path, "init", "project", "--version", "3")
    output = result.stdout + result.stderr
    project = tmp_path / "project"
    config = (project / "config.yaml").read_text()
    assert re.search(r"(?m)^version: 3$", config)
    assert "endpoint: http://localhost:8080" in config
    assert "metadata_directory: metadata" in config
    assert (project / "migrations").is_dir()
    assert (project / "seeds").is_dir()
    metadata = project / "metadata"
    assert "version: 3" in (metadata / "version.yaml").read_text()
    assert (metadata / "databases" / "databases.yaml").read_text().strip() == "[]"
    for name in ("actions.yaml", "actions.graphql", "allow_list.yaml", "remote_schemas.yaml", "query_collections.yaml"):
        assert (metadata / name).is_file(), name
    assert "enableTelemetry: false" in output
    assert "showUpdateNotification: false" in output
    assert "telemetry: disabled, not beaming any data" in output
    assert not (tmp_path / "home" / ".hasura" / "last_update_check_at").exists()
