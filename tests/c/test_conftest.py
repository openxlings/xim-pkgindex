"""Conftest package checks, including offline Rego v1 policy evaluation."""
import hashlib
import json
import os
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
)
from tests.lib.platform_utils import under_test
from tests.lib.xlings_client import place_client
from tests.lib.xpkg_parser import parse_xpkg

ROOT = Path(__file__).resolve().parents[2]
RECIPE = ROOT / "pkgs/c/conftest.lua"
VERSION = os.environ.get("XLINGS_TEST_VERSION") or re.search(
    r'\["latest"\]\s*=\s*\{\s*ref\s*=\s*"([^"]+)"',
    RECIPE.read_text(encoding="utf-8"),
).group(1)


def run_lua(script):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter is unavailable")
    result = subprocess.run([lua, "-", str(RECIPE)], input=script, cwd=ROOT,
                            text=True, capture_output=True, timeout=15)
    assert result.returncode == 0, result.stdout + result.stderr


@pytest.mark.static
def test_metadata():
    meta = parse_xpkg(str(RECIPE))
    for assertion in (assert_required_fields, assert_valid_spec, assert_valid_type,
                      assert_valid_xvm_node_kinds, assert_config_registers_package_name):
        assertion(meta)
    assert_no_typos(str(RECIPE))
    assert meta.spec == "2"
    assert meta.programs == ["conftest"]


@pytest.mark.static
def test_complete_resources_and_updater_urls():
    run_lua('''
import = function() end
assert(loadfile(arg[1]))()
local au = package.extensions.autoupdate
assert(au.source == "https://github.com/open-policy-agent/conftest/releases")
assert(au.resources.GLOBAL.required == true)
assert(au.resources.CN == nil, "unverified mirror")
assert(package.licenses[1] == "Apache-2.0")
for platform, upstream in pairs({linux="Linux", macosx="Darwin", windows="Windows"}) do
    local p = assert(package.xpm[platform])
    local version = assert(p.latest.ref)
    local entry = assert(p[version])
    for arch, alias in pairs({x86_64="x86_64", aarch64="arm64"}) do
        assert(entry.arch_alias[arch] == alias)
        local hash = assert(entry.sha256[arch])
        assert(#hash == 64 and hash:match("^%x+$"))
        local installer = p.source:gsub("%${version}", version):gsub("%${arch_alias}", alias)
        local updater = au.resources.GLOBAL.url[platform][arch]
            :gsub("%${version}", version):gsub("%${tag}", "v" .. version)
        assert(installer == updater, platform .. "/" .. arch .. " updater URL differs")
        assert(installer:find("_" .. upstream .. "_" .. alias, 1, true))
    end
end
''')


@pytest.mark.static
@pytest.mark.parametrize("windows", [False, True])
def test_incomplete_payload_is_not_accepted(windows):
    run_lua('''
import = function() end
local windows = WINDOWS
local dir = windows and "C:/test/conftest" or "/test/conftest"
local exe = windows and "conftest.exe" or "conftest"
local files = {}
os.getenv = function(key) if key == "OS" and windows then return "Windows_NT" end end
os.isfile = function(p) return files[p] == true end
os.isdir = function() return false end
os.tryrm = function() end
fs = {mkdir_p = function() end}
pkginfo = {
    name = function() return "conftest" end,
    install_dir = function() return dir end,
    install_file = function() return "/cache/conftest" .. (windows and ".zip" or ".tar.gz") end,
}
payload = assert(loadfile("libs/payload.lua"))()
assert(loadfile(arg[1]))()
assert(not installed())
for _, file in ipairs({exe, "LICENSE", "README.md"}) do files[dir .. "/" .. file] = true end
assert(installed())
for _, file in ipairs({exe, "LICENSE", "README.md"}) do
    files[dir .. "/" .. file] = nil
    assert(not installed(), "missing " .. file .. " was accepted")
    files[dir .. "/" .. file] = true
end
files = {}
local ok, message = pcall(install)
assert(not ok and message:find("missing extracted file", 1, true))
-- A command that reports success but extracts nothing must not install a package.
files[pkginfo.install_file()] = true
shell = {exec = function() end}
payload.unpack = function() end
ok, message = pcall(install)
assert(not ok and message:find(exe, 1, true), "empty archive extraction was accepted")
'''.replace("WINDOWS", "true" if windows else "false"))


@pytest.mark.isolation
def test_isolation():
    for assertion in (assert_no_exec_xvm, assert_no_bashrc_modification,
                      assert_no_direct_path_modification, assert_no_direct_pkg_manager,
                      assert_uses_new_api):
        assertion(str(RECIPE))
    source = RECIPE.read_text(encoding="utf-8")
    assert set(re.findall(r'import\("([^"]+)"\)', source)) <= {
        "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.xvm",
        "xim.pkgindex.payload", "xim.pkgindex.shell",
    }
    assert not re.search(r"\b(?:path\.|os\.host\(|is_host\(|raise\(|core\.)", source)


def real_home_state(home):
    """Fingerprint routing/registration files that an inherited env could mutate."""
    paths = [home / ".xlings.json", home / "data/versions.json"]
    paths.extend((home / "subos").glob("*/.xlings.json"))
    paths.extend((home / "subos").glob("*/bin/conftest*"))
    return {str(p): (os.readlink(p) if p.is_symlink() else
                     hashlib.sha256(p.read_bytes()).hexdigest())
            for p in paths if os.path.lexists(p)}


@pytest.fixture(scope="module")
def isolated_client(tmp_path_factory):
    xlings = shutil.which("xlings")
    if not xlings:
        pytest.skip("xlings is unavailable")
    original_homes = {Path.home() / ".xlings",
                      Path(os.environ.get("XLINGS_HOME", Path.home() / ".xlings"))}
    original_states = {path: real_home_state(path) for path in original_homes}
    work = tmp_path_factory.mktemp("conftest")
    home = work / "xlings"
    user_home = work / "home"
    user_home.mkdir()
    manager = home / "bin" / ("xlings.exe" if os.name == "nt" else "xlings")
    manager.parent.mkdir(parents=True)
    place_client(manager.parent.parent)
    env = {k: v for k, v in os.environ.items()
           if not k.startswith(("XLINGS_", "XVM_", "XIM_", "CONFTEST_"))}
    env.update(XLINGS_HOME=str(home), HOME=str(user_home), USERPROFILE=str(user_home),
               XDG_CONFIG_HOME=str(work / "config"), XDG_DATA_HOME=str(work / "data"),
               XDG_CACHE_HOME=str(work / "cache"))
    env["PATH"] = str(manager.parent) + os.pathsep + env.get("PATH", "")

    def run(*args):
        result = subprocess.run([str(manager), *args, "--agent"], env=env, cwd=work,
                                text=True, capture_output=True, timeout=180)
        assert result.returncode == 0, result.stdout + result.stderr
        return result.stdout + result.stderr

    run("self", "init", "--home", str(home))
    shutil.copytree(ROOT / "libs", home / "data/xim-pkgindex-local/libs", dirs_exist_ok=True)
    added = run("config", "--add-xpkg", str(RECIPE))
    target = under_test("conftest", VERSION, home=str(home))
    archives = os.environ.get("CONFTEST_TEST_ARCHIVES")
    if archives:
        run("config", "--add-archives", archives)
    try:
        yield work, home, env, run, target
    finally:
        if "nothing to add" not in added:
            run("config", "--remove-xpkg", "conftest")
        for path, state in original_states.items():
            assert real_home_state(path) == state, "real xlings home was modified"


@pytest.mark.index
def test_index_registration_and_search(isolated_client):
    _, home, _, run, _ = isolated_client
    assert "conftest" in run("search", "conftest")
    assert any((home / ("data/" + index + "/pkgs/c/conftest.lua")).is_file()
               for index in ("xim-pkgindex-local", "xim-pkgindex"))


@pytest.fixture(scope="module")
def installed_conftest(isolated_client):
    work, home, env, run, target = isolated_client
    namespace = target.split(":", 1)[0]
    exe = "conftest.exe" if os.name == "nt" else "conftest"
    payload_dir = home / "data/xpkgs" / f"{namespace}-x-conftest" / VERSION
    try:
        run("install", target, "-y")
        assert all((payload_dir / name).is_file() for name in (exe, "LICENSE", "README.md"))
        shims = list((home / "subos").glob("*/bin/" + exe))
        assert shims, "xvm did not create a command shim"
        shim = shims[0]
        assert shim.parent.resolve().is_relative_to(home)
        assert "conftest" in run("list", "conftest")
        yield work, env, shim
    finally:
        run("remove", target, "-y")
        assert not payload_dir.exists(), "payload survived removal"
        assert not list((home / "subos").glob("*/bin/" + exe)), "orphaned shim"
        for manifest in (home / "subos").glob("*/.xlings.json"):
            assert "conftest" not in json.dumps(json.loads(manifest.read_text()).get("workspace"))
        # A registration is a record of the release; the two files of an earlier xlings are read where they are.
        assert not list((home / "data/releases").glob("*conftest*"))
        for manifest in (home / ".xlings.json", home / "data/versions.json"):
            doc = json.loads(manifest.read_text()) if manifest.is_file() else {}
            assert "conftest" not in doc.get("versions", {})
            assert "conftest" not in doc.get("dbIndex", {})
        assert "1 installed" not in run("list", "conftest")


@pytest.mark.lifecycle
def test_installed_version_and_help(installed_conftest):
    work, env, shim = installed_conftest
    for args, expected in ((["--version"], "Conftest: " + VERSION),
                           (["--help"], "Open Policy Agent")):
        result = subprocess.run([str(shim), *args], env=env, cwd=work,
                                text=True, capture_output=True, timeout=15)
        assert result.returncode == 0, result.stdout + result.stderr
        assert expected in result.stdout


@pytest.mark.verify
@pytest.mark.parametrize("suffix", ["json", "yaml"])
@pytest.mark.parametrize("denied", [False, True], ids=["allow", "deny"])
def test_offline_rego_v1_policy(installed_conftest, tmp_path, suffix, denied):
    work, env, shim = installed_conftest
    policy = tmp_path / "policy"
    policy.mkdir()
    (policy / "main.rego").write_text(
        'package main\n\ndeny contains "service must run as non-root" if {\n'
        '    input.service.runAsRoot == true\n}\n', encoding="utf-8")
    source = tmp_path / ("input." + suffix)
    source.write_text(json.dumps({"service": {"runAsRoot": denied}}) if suffix == "json"
                      else f"service:\n  runAsRoot: {str(denied).lower()}\n", encoding="utf-8")
    result = subprocess.run([str(shim), "test", str(source), "--policy", str(policy),
                             "--output", "json"], env=env, cwd=work,
                            text=True, capture_output=True, timeout=15)
    assert result.returncode == int(denied), result.stdout + result.stderr
    output = json.loads(result.stdout)
    assert len(output) == 1
    assert output[0]["successes"] == int(not denied)
    if denied:
        assert [failure["msg"] for failure in output[0]["failures"]] == [
            "service must run as non-root"]
    else:
        assert not output[0].get("failures")
