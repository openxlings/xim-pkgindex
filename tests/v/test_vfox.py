"""Portable vfox lifecycle and offline configuration, never shell activation."""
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
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "vfox"
PKG_FILE = "pkgs/v/vfox.lua"
ROOT = Path(__file__).resolve().parents[2]
VERSION = "1.1.0"
BUNDLED = (
    "LICENSE", "README.md", "completions/bash_autocomplete",
    "completions/powershell_autocomplete.ps1", "completions/vfox.fish",
    "completions/zsh_autocomplete",
)


def _lua(source):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter unavailable")
    return subprocess.run(
        [lua, "-", str(ROOT / PKG_FILE)], input=source, cwd=ROOT,
        capture_output=True, text=True, check=True, timeout=10,
    ).stdout


def _isolated_env():
    assert os.environ.get("XLINGS_HOME"), "Integration tests require a throwaway XLINGS_HOME"
    env = {key: value for key, value in os.environ.items()
           if not key.startswith("XLINGS_") or key in (
               "XLINGS_HOME", "XLINGS_TEST_VERSION", "XLINGS_TEST_SUBOS",
           )}
    home = Path(xlings_home()).resolve()
    subos = os.environ.get("XLINGS_TEST_SUBOS", "default")
    root = home / "subos" / subos
    assert root.resolve().is_relative_to(home), "SubOS must stay inside the throwaway home"
    env.update({
        "XLINGS_ACTIVE_SUBOS": subos,
        "XLINGS_BIN": str(root / "bin"),
        "XLINGS_SUBOS_LIB": str(root / "lib"),
        "XLINGS_SUBOS_LIBS": str(root / "lib"),
    })
    return env


def _xlings(*args):
    assert os.environ.get("XLINGS_HOME"), "Integration tests require a throwaway XLINGS_HOME"
    suffix = ".exe" if os.name == "nt" else ""
    executable = Path(xlings_home()) / "bin" / ("xlings" + suffix)
    if not executable.is_file():
        executable = shutil.which("xlings")
    assert executable, "Native xlings executable required"
    if args and args[0] in ("install", "remove"):
        args = (*args, "--subos", _isolated_env()["XLINGS_ACTIVE_SUBOS"])
    result = subprocess.run(
        [str(executable), *args], env=_isolated_env(), capture_output=True, text=True, timeout=180,
    )
    assert result.returncode == 0, result.stdout + result.stderr
    assert "[error]" not in result.stdout + result.stderr, result.stdout + result.stderr
    return result.stdout


class TestStatic:
    @pytest.mark.static
    def test_metadata(self):
        meta = parse_xpkg(PKG_FILE)
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert meta.spec == "2"
        assert_valid_type(meta)
        assert_no_typos(PKG_FILE)
        assert_valid_xvm_node_kinds(meta)
        assert_config_registers_package_name(meta)
        assert meta.programs == [PKG]

    @pytest.mark.static
    def test_six_official_resources_and_autoupdate(self):
        _lua(r'''
function import() end
assert(loadfile(arg[1]))()
assert(#package.archs == 2)
assert(package.archs[1] == "x86_64" and package.archs[2] == "aarch64")
assert(package.repo == "https://github.com/version-fox/vfox")
assert(package.licenses[1] == "Apache-2.0")
local auto = assert(package.extensions.autoupdate)
assert(auto.source == package.repo .. "/releases")
assert(auto.resources.GLOBAL.required == true)
assert(auto.resources.CN == nil)
local count = 0
for _, platform in ipairs({"linux", "macosx", "windows"}) do
    local entry = assert(package.xpm[platform])
    assert(entry.latest.ref == "1.1.0")
    assert(entry.deps == nil)
    local upstream = platform == "macosx" and "macos" or platform
    local ext = platform == "windows" and ".zip" or ".tar.gz"
    for _, arch in ipairs({"x86_64", "aarch64"}) do
        local digest = assert(entry["1.1.0"].sha256[arch])
        assert(#digest == 64 and digest:match("^[a-f0-9]+$"))
        local expected = package.repo .. "/releases/download/v1.1.0/vfox_1.1.0_"
                         .. upstream .. "_" .. arch .. ext
        local url = entry.source:gsub("${version}", "1.1.0"):gsub("${arch}", arch)
        assert(url == expected, url)
        local update = assert(auto.resources.GLOBAL.url[platform][arch])
        update = update:gsub("${tag}", "v1.1.0"):gsub("${version}", "1.1.0")
        assert(update == expected, update)
        count = count + 1
    end
end
assert(count == 6)
''')

    @pytest.mark.static
    @pytest.mark.parametrize("windows", [False, True])
    def test_hooks_require_payload_and_own_only_vfox(self, windows):
        _lua(('local windows = ' + str(windows).lower() + '\n') + r'''
function import() end
local archive = windows and "C:\\cache\\vfox_1.1.0_windows_aarch64.zip"
                        or "/cache/vfox_1.1.0_linux_x86_64.tar.gz"
local files, unpacked, registered, removed = {}, false, false, false
pkginfo = { install_file = function() return archive end,
            install_dir = function() return "/payload/vfox" end }
payload = {
    present = function(required)
        for _, name in ipairs(required) do if not files[name] then return false end end
        return true
    end,
    unpack = function(opt)
        local expected = windows and "vfox_1.1.0_windows_aarch64"
                                 or "vfox_1.1.0_linux_x86_64"
        assert(opt.extracted == expected and opt.strip == 1)
        unpacked = true
    end,
    require = function(required)
        assert(unpacked)
        for _, name in ipairs(required) do assert(files[name], "missing: " .. name) end
        return true
    end,
}
xvm = {
    add = function(name, opt)
        assert(name == "vfox" and opt.bindir == "/payload/vfox")
        registered = true
    end,
    remove = function(name) assert(name == "vfox"); removed = true end,
}
log = { info = function(message) assert(message:find("explicit user action", 1, true)) end }
assert(loadfile(arg[1]))()
assert(not installed(), "A host command must not count as this payload")
local exe = windows and "vfox.exe" or "vfox"
files[exe] = true
assert(not installed(), "An incomplete archive must not count as installed")
assert(not pcall(install), "Missing required archive files must fail")
for _, name in ipairs({"LICENSE", "README.md", "completions/bash_autocomplete",
    "completions/powershell_autocomplete.ps1", "completions/vfox.fish",
    "completions/zsh_autocomplete"}) do files[name] = true end
assert(install() and installed())
files[exe] = nil
assert(not installed(), "A missing executable must invalidate installed()")
assert(config() and registered)
assert(uninstall() and removed)
''')


class TestIsolation:
    @pytest.mark.isolation
    def test_subos_only(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)

    @pytest.mark.isolation
    def test_portable_hooks_do_not_activate_or_install_sdks(self):
        source = (ROOT / PKG_FILE).read_text(encoding="utf-8")
        assert set(re.findall(r'import\("([^"]+)"\)', source)) == {
            "xim.libxpkg.pkginfo", "xim.libxpkg.xvm", "xim.libxpkg.log",
            "xim.pkgindex.payload",
        }
        assert not re.search(r'\b(?:path\.|os\.host\(|os\.exec|os\.iorun|system\.exec|raise\()', source)
        assert "vfox activate" not in source


class TestIndex:
    @pytest.mark.index
    def test_register_and_search(self):
        local_libs = Path(xlings_home()) / "data" / "xim-pkgindex-local" / "libs"
        assert os.environ.get("XLINGS_HOME"), "Set a throwaway XLINGS_HOME"
        shutil.copytree(ROOT / "libs", local_libs, dirs_exist_ok=True)
        _xlings("config", "--add-xpkg", str(ROOT / PKG_FILE))
        assert PKG in _xlings("search", under_test(PKG), "--agent")


@pytest.fixture(scope="module")
def installed_vfox():
    assert os.environ.get("XLINGS_HOME"), "Set a throwaway XLINGS_HOME"
    shutil.copytree(
        ROOT / "libs", Path(xlings_home()) / "data" / "xim-pkgindex-local" / "libs",
        dirs_exist_ok=True,
    )
    version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
    target = under_test(PKG, version)
    home = Path(xlings_home())
    base = home / "subos"
    subos = _isolated_env()["XLINGS_ACTIVE_SUBOS"]
    suffix = ".exe" if os.name == "nt" else ""
    shim = base / subos / "bin" / (PKG + suffix)
    namespace = under_test(PKG).split(":", 1)[0]
    directory = home / "data" / "xpkgs" / f"{namespace}-x-{PKG}" / version
    _xlings("install", target, "--yes", "--agent")
    try:
        assert shim.is_file(), f"Missing xvm route: {shim}"
        assert (directory / (PKG + suffix)).is_file(), f"Missing real payload: {directory}"
        for asset in BUNDLED:
            assert (directory / asset).is_file(), f"Missing bundled file: {asset}"
        registry = json.loads((shim.parent.parent / ".xlings.json").read_text(encoding="utf-8"))
        assert (registry.get("workspace") or {}).get(PKG)
        yield shim, directory
    finally:
        _xlings("remove", target, "--yes", "--agent")
        assert not shim.exists() and not shim.is_symlink(), "Uninstall left an xvm shim"
        assert not directory.exists(), "Uninstall left the payload"
        registry = json.loads((shim.parent.parent / ".xlings.json").read_text(encoding="utf-8"))
        assert not (registry.get("workspace") or {}).get(PKG), "Uninstall left its xvm node"


@pytest.fixture
def vfox_cli(installed_vfox, tmp_path):
    shim, _ = installed_vfox
    env = {key: value for key, value in _isolated_env().items()
           if not key.startswith(("VFOX_", "__VFOX_"))}
    for key, folder in {
        "HOME": "home", "USERPROFILE": "home", "XDG_CONFIG_HOME": "config",
        "XDG_CACHE_HOME": "cache", "XDG_DATA_HOME": "data", "APPDATA": "appdata",
        "LOCALAPPDATA": "localappdata", "VFOX_HOME": "shared",
    }.items():
        directory = tmp_path / folder
        directory.mkdir(exist_ok=True)
        env[key] = str(directory)

    def run(*args, success=True):
        result = subprocess.run(
            [str(shim), *args], cwd=tmp_path, env=env, stdin=subprocess.DEVNULL,
            capture_output=True, text=True, timeout=15,
        )
        if success:
            assert result.returncode == 0, result.stdout + result.stderr
        return result

    return run, tmp_path


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_payload_survives_reinstall(self, installed_vfox):
        _, directory = installed_vfox
        suffix = ".exe" if os.name == "nt" else ""
        before = (directory / (PKG + suffix)).stat()
        _xlings("install", under_test(PKG, os.environ.get("XLINGS_TEST_VERSION", VERSION)), "--yes", "--agent")
        after = (directory / (PKG + suffix)).stat()
        assert (before.st_size, before.st_mtime_ns) == (after.st_size, after.st_mtime_ns)


class TestVerify:
    @pytest.mark.verify
    def test_version(self, vfox_cli):
        run, _ = vfox_cli
        assert os.environ.get("XLINGS_TEST_VERSION", VERSION) in run("--version").stdout

    @pytest.mark.verify
    def test_offline_configuration_round_trip(self, vfox_cli):
        run, sandbox = vfox_cli
        run("config", "gitignore.enable", "false")
        assert run("config", "gitignore.enable").stdout.strip() == "false"
        run("config", "--unset", "gitignore.enable")
        assert run("config", "gitignore.enable").stdout.strip() == "true"
        config = sandbox / "home" / ".vfox" / "config.yaml"
        assert config.is_file(), "Real CLI must persist its configuration in the temporary HOME"
        assert "gitignore.enable = true" in run("config", "--list").stdout
        for profile in (".bashrc", ".zshrc", ".profile"):
            assert not (sandbox / "home" / profile).exists()
        for name in ("plugin", "cache"):
            assert not list((sandbox / "shared" / name).glob("*")), "Smoke must not install plugins/SDKs"

    @pytest.mark.verify
    def test_invalid_setting_rejected_without_rewriting_config(self, vfox_cli):
        run, sandbox = vfox_cli
        run("config", "gitignore.enable", "false")
        config = sandbox / "home" / ".vfox" / "config.yaml"
        before = config.read_bytes()
        result = run("config", "notARealSetting", "true", success=False)
        assert result.returncode != 0
        assert "unknown config key" in result.stdout + result.stderr
        assert config.read_bytes() == before
