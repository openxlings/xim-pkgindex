"""Official Flipt payload completeness and offline feature/config validation."""
import io
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tarfile

import pytest

from tests.lib.assertions import (
    assert_config_registers_package_name, assert_no_bashrc_modification,
    assert_no_direct_path_modification, assert_no_direct_pkg_manager,
    assert_no_exec_xvm, assert_no_typos, assert_required_fields,
    assert_uses_new_api, assert_valid_spec, assert_valid_type,
    assert_valid_xvm_node_kinds,
)
from tests.lib.platform_utils import current_platform, under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "flipt"
PKG_FILE = "pkgs/f/flipt.lua"
VERSION = "2.14.2"
REPO = Path(__file__).resolve().parents[2]
SUPPORTED = current_platform() in ("linux", "macosx")


def _lua(script, *args):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua is required for recipe contract checks")
    return subprocess.run([lua, "-", PKG_FILE, *map(str, args)], input=script,
                          text=True, capture_output=True, check=True,
                          cwd=REPO, timeout=15)


def _xlings(*args):
    binary = Path(xlings_home()) / "bin" / "xlings"
    command = str(binary) if binary.is_file() else shutil.which("xlings")
    assert command, "xlings is required"
    result = subprocess.run([command, *args], capture_output=True, text=True,
                            encoding="utf-8", errors="replace", timeout=240)
    output = result.stdout + result.stderr
    assert result.returncode == 0 and "[error]" not in output.lower(), output
    return output


def _shim():
    root = Path(xlings_home()) / "subos"
    for subos in (os.environ.get("XLINGS_TEST_SUBOS", "current"), "default"):
        shim = root / subos / "bin" / PKG
        if shim.is_file():
            return shim
    pytest.fail("Flipt shim is missing")


@pytest.mark.static
def test_metadata_and_resources():
    meta = parse_xpkg(PKG_FILE)
    assert_required_fields(meta)
    assert_valid_spec(meta)
    assert meta.spec == "2"
    assert_valid_type(meta)
    assert_no_typos(PKG_FILE)
    assert_valid_xvm_node_kinds(meta)
    assert_config_registers_package_name(meta)
    assert meta.programs == [PKG]
    assert set(meta.platforms) == {"linux", "macosx"}
    _lua(r'''
import = function() end
dofile(arg[1])
assert(package.licenses[1] == "FCL-1.0-MIT")
assert(package.xvm_enable)
local auto = package.extensions.autoupdate
assert(auto.source == "https://github.com/flipt-io/flipt/releases")
assert(auto.resources.GLOBAL.required and auto.resources.CN == nil)
local count = 0
for platform, osname in pairs({linux = "linux", macosx = "darwin"}) do
    local section = package.xpm[platform]
    local version = section.latest.ref
    local entry = section[version]
    for _, arch in ipairs(package.archs) do
        local hash = entry.sha256[arch]
        assert(#hash == 64 and hash:match("^[0-9a-f]+$"))
        local alias = ({x86_64 = "x86_64", aarch64 = "arm64"})[arch]
        assert(entry.arch_alias[arch] == alias)
        local url = section.source:gsub("%${version}", version):gsub("%${arch_alias}", alias)
        local update = auto.resources.GLOBAL.url[platform][arch]:gsub("%${tag}", "v" .. version)
        assert(url == update)
        assert(url:find("/flipt_" .. osname .. "_" .. alias .. ".tar.gz", 1, true))
        count = count + 1
    end
end
assert(count == 4)
assert(package.xpm.windows == nil and auto.resources.GLOBAL.url.windows == nil)
''')


@pytest.mark.static
@pytest.mark.skipif(os.name == "nt", reason="POSIX tar archive install hook")
@pytest.mark.parametrize("missing", [None, "flipt", "LICENSE"])
def test_archive_completeness_and_quoted_paths(tmp_path, missing):
    """An incomplete extraction must fail rather than register an empty install."""
    archive = tmp_path / "upstream's archive.tar.gz"
    target = tmp_path / "payload's files"
    with tarfile.open(archive, "w:gz") as bundle:
        for name in ("flipt", "LICENSE"):
            if name != missing:
                content = b"fixture payload\n"
                info = tarfile.TarInfo(name)
                info.size = len(content)
                bundle.addfile(info, io.BytesIO(content))
    _lua(r'''
import = function() end
dofile(arg[1])
os.host = function() return "linux" end
os.isfile = function(path)
    local file = io.open(path, "rb")
    if not file then return false end
    file:close()
    return true
end
system = { exec = function(command)
    local ok = os.execute(command)
    if not ok then error("command failed: " .. command) end
end }
shell = assert(loadfile("libs/shell.lua"))()
payload = assert(loadfile("libs/payload.lua"))()
fs = { mkdir_p = function(path) shell.exec({"mkdir", "-p", path}) end }
os.tryrm = function(path) shell.exec({"rm", "-rf", path}) end
pkginfo = {
    install_dir = function() return arg[2] end,
    install_file = function() return arg[3] end,
    name = function() return "flipt" end,
}
assert(not installed())
local ok, message = pcall(install)
if arg[4] == "complete" then
    assert(ok, message)
    assert(installed())
else
    assert(not ok and message:find(arg[4], 1, true), tostring(message))
    assert(not installed())
end
''', target, archive, missing or "complete")


@pytest.mark.isolation
def test_isolation():
    assert_no_exec_xvm(PKG_FILE)
    assert_no_bashrc_modification(PKG_FILE)
    assert_no_direct_path_modification(PKG_FILE)
    assert_no_direct_pkg_manager(PKG_FILE)
    assert_uses_new_api(PKG_FILE)
    src = (REPO / PKG_FILE).read_text()
    assert set(re.findall(r'import\("([^"]+)"\)', src)) <= {
        "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.xvm",
        "xim.pkgindex.payload", "xim.pkgindex.shell",
    }
    assert not re.search(r'\b(?:path\.|os\.host\(|is_host\(|raise\()', src)


@pytest.mark.index
@pytest.mark.skipif(not SUPPORTED, reason="No official Windows binary")
def test_register():
    _xlings("config", "--add-xpkg", str(REPO / PKG_FILE))


@pytest.mark.lifecycle
@pytest.mark.skipif(not SUPPORTED, reason="No official Windows binary")
def test_install():
    version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
    _xlings("install", under_test(PKG, version), "--yes")
    _shim()
    roots = (Path(xlings_home()) / "data" / "xpkgs").glob("*-x-flipt/" + version)
    assert any((root / "flipt").is_file() and (root / "LICENSE").is_file()
               for root in roots)


@pytest.mark.verify
@pytest.mark.skipif(not SUPPORTED, reason="No official Windows binary")
def test_version():
    result = subprocess.run([str(_shim()), "--version"], capture_output=True,
                            text=True, check=True, timeout=15)
    version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
    assert f"Version: v{version}" in result.stdout


@pytest.mark.verify
@pytest.mark.skipif(not SUPPORTED, reason="No official Windows binary")
def test_offline_config_and_feature_validation(tmp_path):
    """No server, remote Git repository, credentials, or network is needed."""
    env = {key: value for key, value in os.environ.items()
           if not key.startswith("FLIPT_")}
    env.update(HOME=str(tmp_path), XDG_CONFIG_HOME=str(tmp_path / ".config"),
               DO_NOT_TRACK="1", FLIPT_LOG_LEVEL="ERROR")
    command = str(_shim())
    config = tmp_path / "custom config.yml"
    result = subprocess.run([command, "config", "init", "--force", "--config", str(config)],
                            env=env, cwd=tmp_path, capture_output=True, text=True, timeout=15)
    assert result.returncode == 0, result.stdout + result.stderr
    assert 'version: "2.0"' in config.read_text()
    original_config = config.read_bytes()
    valid = ('version: "1.5"\nnamespace: default\nflags:\n'
             '  - key: package-smoke\n    name: Package Smoke\n'
             '    type: BOOLEAN_FLAG_TYPE\n    enabled: true\n')
    features = tmp_path / "features.yml"
    features.write_text(valid)
    result = subprocess.run([command, "validate", "--work-dir", str(tmp_path), features.name],
                            env=env, cwd=tmp_path, capture_output=True, text=True, timeout=15)
    assert result.returncode == 0, result.stdout + result.stderr
    assert features.read_text() == valid
    features.write_text(valid.replace("BOOLEAN_FLAG_TYPE", "INVALID_FLAG_TYPE"))
    result = subprocess.run([command, "validate", "--format", "json", "--work-dir",
                             str(tmp_path), features.name], env=env, cwd=tmp_path,
                            capture_output=True, text=True, timeout=15)
    assert result.returncode == 1, result.stdout + result.stderr
    errors = json.loads(result.stdout.strip().splitlines()[-1])
    assert any("INVALID_FLAG_TYPE" in error["message"] and
               error["location"]["file"] == features.name for error in errors)
    assert config.read_bytes() == original_config
