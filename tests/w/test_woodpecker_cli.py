"""Official CLI resources, isolated payload hooks, and offline pipeline linting."""
import json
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
)
from tests.lib.xlings_client import place_client
from tests.lib.xpkg_parser import parse_xpkg

ROOT = Path(__file__).resolve().parents[2]
PKG_FILE = "pkgs/w/woodpecker-cli.lua"
VERSION = "3.21.0"
# The official release's checksums.txt, not locally invented resource hashes.
HASHES = {
    ("linux", "x86_64"): "47b14c4fe14ade8555519c7b4b8948922d89e4baeb7b23ae7c504e520094f239",
    ("linux", "aarch64"): "7f44010b207c0c7154c00041cf0a0ae6fc35941fa0a5193e4934b7d3b795df2d",
    ("macosx", "x86_64"): "c522371c360d891d433882071428ef92ef2c476c877d3111368319d0e9098312",
    ("macosx", "aarch64"): "a91871cfc64d621123f7c4126419e8eef26cad1fb5d4b343d02b801ef22b270a",
    ("windows", "x86_64"): "a5db3caf796c2a9e9f7f40acc94e2f8697f2aae75019e7a28b6de777a18bca6d",
}


def _lua(script, *args):
    executable = shutil.which("lua5.4") or shutil.which("lua")
    assert executable, "Lua is required for executable recipe checks"
    result = subprocess.run(
        [executable, "-", PKG_FILE, *args], input=script, cwd=ROOT,
        text=True, capture_output=True, timeout=15,
    )
    assert result.returncode == 0, result.stdout + result.stderr
    return result.stdout


def _run(argv, env, *, success=True, timeout=180):
    result = subprocess.run(
        [str(arg) for arg in argv], env=env, cwd=ROOT,
        text=True, encoding="utf-8", errors="replace",
        capture_output=True, timeout=timeout,
    )
    output = result.stdout + result.stderr
    assert (result.returncode == 0) == success, output
    if success:
        assert "[error]" not in output.lower(), output
    return result


@pytest.mark.static
def test_metadata():
    meta = parse_xpkg(PKG_FILE)
    assert_required_fields(meta)
    assert_valid_spec(meta)
    assert_valid_type(meta)
    assert_valid_xvm_node_kinds(meta)
    assert_no_typos(PKG_FILE)
    assert meta.spec == "2"
    assert meta.name == "woodpecker-cli"
    assert meta.programs == ["woodpecker-cli"]
    assert meta.has_xvm_enable
    assert set(meta.platforms) == {"linux", "macosx", "windows"}


@pytest.mark.static
def test_official_matrix_and_updater_agree():
    rows = _lua(r'''
function import() end
assert(loadfile(arg[1]))()
assert(package.licenses[1] == "Apache-2.0")
local auto = assert(package.extensions.autoupdate)
assert(auto.source == "https://github.com/woodpecker-ci/woodpecker/releases")
assert(auto.resources.GLOBAL.required == true)
assert(auto.resources.CN == nil, "no verified CN mirror")
for _, platform in ipairs({"linux", "macosx", "windows"}) do
    local p = assert(package.xpm[platform])
    local version = assert(p.latest.ref)
    local entry = assert(p[version])
    assert(p.deps == nil, "standalone binaries need no extra runtime")
    for arch, digest in pairs(entry.sha256) do
        local url = p.source.GLOBAL:gsub("%${version}", version)
                            :gsub("%${arch_alias}", assert(entry.arch_alias[arch]))
        local template = assert(auto.resources.GLOBAL.url[platform][arch])
        assert(template:gsub("%${tag}", "v" .. version) == url)
        print(platform .. "\t" .. arch .. "\t" .. version .. "\t" .. url .. "\t" .. digest)
    end
    for arch in pairs(auto.resources.GLOBAL.url[platform]) do
        assert(entry.sha256[arch], "updater must not invent an architecture")
    end
end
assert(package.xpm.windows[package.xpm.windows.latest.ref].sha256.aarch64 == nil)
''').splitlines()
    actual = {}
    for row in rows:
        platform, arch, version, url, checksum = row.split("\t")
        asset_os = "darwin" if platform == "macosx" else platform
        asset_arch = {"x86_64": "amd64", "aarch64": "arm64"}[arch]
        suffix = "zip" if platform == "windows" else "tar.gz"
        assert version == VERSION
        assert url == (
            f"https://github.com/woodpecker-ci/woodpecker/releases/download/v{VERSION}/"
            f"woodpecker-cli_{asset_os}_{asset_arch}.{suffix}"
        )
        actual[platform, arch] = checksum
    assert actual == HASHES


@pytest.mark.static
@pytest.mark.parametrize("target", ["linux-amd64", "linux-arm64", "darwin-amd64", "darwin-arm64", "windows-amd64"])
def test_payload_hooks(target):
    _lua(r'''
function import() end
local target = arg[2]
local windows = target:match("^windows") ~= nil
local exe = windows and "woodpecker-cli.exe" or "woodpecker-cli"
local archive = "/download/woodpecker-cli_" .. target .. (windows and ".zip" or ".tar.gz")
local dir = "/store with spaces/woodpecker-cli"
local files, commands, registrations = {}, {}, {}
local extract_zip = true
os.host = function() return windows and "windows" or "linux" end
os.getenv = function(key) return key == "SystemRoot" and "C:\\Windows" or nil end
os.isfile = function(path) return files[path] == true end
os.isdir = function() return false end
os.tryrm = function(path)
    for name in pairs(files) do
        if name:sub(1, #path + 1) == path .. "/" then files[name] = nil end
    end
end
os.mv = function(src, dst)
    assert(files[src], "missing source: " .. src)
    files[src], files[dst] = nil, true
end
fs = {mkdir_p = function() end}
log = {info = function() end}
pkginfo = {
    name = function() return "woodpecker-cli" end,
    install_file = function() return archive end,
    install_dir = function() return dir end,
}
system = {exec = function(command)
    commands[#commands + 1] = command
    if windows and extract_zip then files[dir .. "/" .. exe] = true end
end}
xvm = {
    add = function(name, options)
        registrations[#registrations + 1] = {"add", name, options.bindir}
    end,
    remove = function(name) registrations[#registrations + 1] = {"remove", name} end,
}
winpath = assert(loadfile("libs/winpath.lua"))()
payload = assert(loadfile("libs/payload.lua"))()
shell = assert(loadfile("libs/shell.lua"))()
assert(loadfile(arg[1]))()
assert(not installed())
files["/download/unrelated"] = true
files[dir .. "/stale"] = true
if not windows then files["/download/" .. exe] = true end
assert(install())
assert(installed())
assert(files[dir .. "/" .. exe])
assert(files["/download/unrelated"], "must not move a shared download directory")
assert(not files[dir .. "/stale"])
assert(#commands == 1)
if windows then
    assert(commands[1]:find("C:\\Windows\\System32\\tar.exe", 1, true) == 1)
else
    assert(commands[1] == "'chmod' '+x' '/store with spaces/woodpecker-cli/woodpecker-cli'")
end
assert(config())
assert(#registrations == 1)
assert(registrations[1][1] == "add" and registrations[1][2] == "woodpecker-cli")
assert(registrations[1][3] == dir)
assert(uninstall())
assert(#registrations == 2 and registrations[2][1] == "remove")
assert(registrations[2][2] == "woodpecker-cli")
files[dir .. "/" .. exe] = nil
assert(not installed(), "missing executable must invalidate installation")
extract_zip = false
local ok, err = pcall(install)
assert(not ok, "missing payload must fail closed even if extraction returned successfully")
assert(tostring(err):find(windows and "files missing" or "extracted binary missing", 1, true))
''', target)


@pytest.mark.isolation
def test_no_user_environment_or_service_changes():
    assert_no_exec_xvm(PKG_FILE)
    assert_no_bashrc_modification(PKG_FILE)
    assert_no_direct_path_modification(PKG_FILE)
    assert_no_direct_pkg_manager(PKG_FILE)
    assert_uses_new_api(PKG_FILE)
    source = (ROOT / PKG_FILE).read_text()
    assert set(re.findall(r'import\("([^\"]+)"\)', source)) <= {
        "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.xvm",
        "xim.pkgindex.payload", "xim.pkgindex.shell",
    }
    assert not re.search(r'\b(?:path\.|os\.host\(|is_host\(|raise\(|try\s*\{)', source)


@pytest.fixture(scope="module")
def sandbox(tmp_path_factory):
    manager = shutil.which("xlings")
    assert manager, "xlings is required for index and lifecycle checks"
    root = tmp_path_factory.mktemp("woodpecker-cli")
    home, xhome = root / "home", root / "xlings"
    home.mkdir()
    (xhome / "bin").mkdir(parents=True)
    suffix = ".exe" if os.name == "nt" else ""
    executable = xhome / "bin" / ("xlings" + suffix)
    place_client(executable.parent.parent)
    bindir = xhome / "subos/default/bin"
    inherited = {
        key: value for key, value in os.environ.items()
        if not key.startswith(("XLINGS_", "XVM_", "XIM_", "WOODPECKER_"))
    }
    env = {
        **inherited, "HOME": str(home), "USERPROFILE": str(home),
        "XLINGS_HOME": str(xhome), "XLINGS_ACTIVE_SUBOS": "default",
        "XLINGS_BIN": str(bindir), "XLINGS_SUBOS_LIBS": str(bindir.parent / "lib"),
        "XLINGS_SUBOS_LIB": str(bindir.parent / "lib"),
        "XDG_CONFIG_HOME": str(root / "config"), "XDG_CACHE_HOME": str(root / "cache"),
        "XDG_DATA_HOME": str(root / "data"), "XDG_STATE_HOME": str(root / "state"),
        "BASH_ENV": os.devnull, "PATH": str(bindir) + os.pathsep + os.environ["PATH"],
        "WOODPECKER_DISABLE_UPDATE_CHECK": "true",
    }
    try:
        _run([executable, "self", "init", "--home", xhome, "--agent"], env)
        _run([executable, "config", "--mirror", "GLOBAL", "--agent"], env)
        _run([executable, "update", "--yes", "--agent"], env)
        # Real index modules, not libxpkg's permissive unknown-import stubs.
        for index in ("xim-pkgindex", "xim-pkgindex-local"):
            shutil.copytree(ROOT / "libs", xhome / "data" / index / "libs", dirs_exist_ok=True)
        _run([executable, "config", "--add-xpkg", ROOT / PKG_FILE, "--agent"], env)
        local = xhome / "data/xim-pkgindex-local" / PKG_FILE
        package = ("local:" if local.is_file() else "xim:") + "woodpecker-cli"
        yield executable, env, bindir / ("woodpecker-cli" + suffix), package
    finally:
        shutil.rmtree(root)


@pytest.fixture(scope="module")
def installed(sandbox):
    executable, env, binary, package = sandbox
    version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
    try:
        _run([executable, "install", f"{package}@{version}", "--subos", "default", "--yes", "--agent"], env)
        assert binary.is_file(), "missing Woodpecker CLI shim"
        namespace = package.split(":", 1)[0]
        payload = Path(env["XLINGS_HOME"]) / "data/xpkgs" / f"{namespace}-x-woodpecker-cli" / version
        assert (payload / binary.name).is_file(), "success without the actual CLI payload"
        assert not any(payload.glob("woodpecker-agent*"))
        assert not any(payload.glob("woodpecker-server*"))
        yield binary, env, payload
    finally:
        _run([executable, "remove", package, "--subos", "default", "--yes", "--agent"], env)
        assert not binary.exists(), "uninstall left a CLI shim"
        registry = Path(env["XLINGS_HOME"]) / "subos/default/.xlings.json"
        if registry.is_file():
            assert "woodpecker-cli" not in (json.loads(registry.read_text()).get("workspace") or {})
        store = Path(env["XLINGS_HOME"]) / "data/xpkgs" / (package.split(":", 1)[0] + "-x-woodpecker-cli") / version
        assert not store.exists(), "uninstall left the versioned payload"
        _run([executable, "remove", package, "--subos", "default", "--yes", "--agent"], env)


@pytest.mark.index
def test_register_and_search(sandbox):
    executable, env, _, package = sandbox
    assert package in _run([executable, "search", "woodpecker-cli", "--agent"], env).stdout


@pytest.mark.lifecycle
def test_install_and_idempotence(installed, sandbox):
    binary, env, _ = installed
    executable, _, _, package = sandbox
    version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
    assert os.access(binary, os.X_OK)
    result = _run([executable, "install", f"{package}@{version}", "--subos", "default", "--yes", "--agent"], env)
    assert "already installed" in result.stdout.lower()
    assert "woodpecker-cli" in _run([executable, "list", "woodpecker-cli", "--agent"], env).stdout


@pytest.mark.verify
def test_version_and_offline_lint(installed, tmp_path):
    binary, env, _ = installed
    expected = os.environ.get("XLINGS_TEST_VERSION", VERSION)
    assert expected in _run([binary, "--version"], env).stdout
    # Neither token nor CI server is needed. A deliberately unreachable server
    # prevents an accidental successful service-backed check from passing.
    offline_env = {
        **env, "WOODPECKER_CONFIG": str(tmp_path / "config.json"),
        "WOODPECKER_SERVER": "http://127.0.0.1:1", "WOODPECKER_TOKEN": "",
    }
    valid = tmp_path / "valid.yaml"
    valid.write_text(
        "when:\n  - event: push\nsteps:\n  - name: hello\n"
        "    image: alpine:3.21\n    commands:\n      - echo hello\n",
        encoding="utf-8",
    )
    _run([binary, "lint", "--strict", valid], offline_env, timeout=15)
    invalid = tmp_path / "invalid.yaml"
    invalid.write_text("steps: [\n", encoding="utf-8")
    result = _run([binary, "lint", invalid], offline_env, success=False, timeout=15)
    assert "yaml" in (result.stdout + result.stderr).lower()
