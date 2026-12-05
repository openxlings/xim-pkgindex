"""neilotoole/sq resources and isolated, real CSV-query lifecycle (not Sequoia sq)."""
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
from tests.lib.platform_utils import under_test
from tests.lib.xpkg_parser import parse_xpkg

ROOT = Path(__file__).resolve().parents[2]
PKG_FILE = "pkgs/s/sq.lua"
VERSION = "0.55.0"
SUFFIX = ".exe" if os.name == "nt" else ""
TARGET = "serene:sq@" + VERSION  # set by isolated_xlings
NAMESPACE = "serene"


def run_lua(source):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    assert lua, "Lua is required to evaluate the recipe"
    return subprocess.run([lua, "-", PKG_FILE], input=source, cwd=ROOT,
                          text=True, capture_output=True, check=True, timeout=30)


@pytest.fixture(scope="module")
def isolated_xlings(tmp_path_factory):
    """Never install/remove in the caller's home, even when running L2 alone."""
    old_home = Path(os.environ.get("XLINGS_HOME", Path.home() / ".xlings"))
    binary = old_home / "bin" / ("xlings" + SUFFIX)
    if not binary.is_file():
        found = shutil.which("xlings")
        assert found, "xlings is required for native package tests"
        binary = Path(found)
    home = tmp_path_factory.mktemp("sq-xlings")
    bindir = home / "bin"
    bindir.mkdir()
    local_binary = bindir / ("xlings" + SUFFIX)
    shutil.copy2(binary.resolve(), local_binary)
    for index in ("xim-pkgindex-local", "xim-pkgindex"):
        shutil.copytree(ROOT / "libs", home / "data" / index / "libs")
    subos = home / "subos" / "default"
    for directory in (subos / "bin", subos / "lib", home / "user"):
        directory.mkdir(parents=True, exist_ok=True)
    # An inherited XLINGS_BIN overrides XLINGS_HOME and can modify the real bin.
    env = {key: value for key, value in os.environ.items() if not key.startswith("XLINGS_")}
    env.update(XLINGS_HOME=str(home), XLINGS_ACTIVE_SUBOS="default",
               XLINGS_BIN=str(subos / "bin"), XLINGS_SUBOS_LIB=str(subos / "lib"),
               XLINGS_SUBOS_LIBS=str(subos / "lib"), HOME=str(home / "user"),
               USERPROFILE=str(home / "user"), XDG_CONFIG_HOME=str(home / "config"),
               XDG_CACHE_HOME=str(home / "cache"), APPDATA=str(home / "config"),
               LOCALAPPDATA=str(home / "cache"))

    def run(*args):
        command = [str(local_binary), *args]
        if args[0] in ("install", "remove"):
            command.extend(("--subos", "default"))
        result = subprocess.run(command, env=env, cwd=ROOT,
                                capture_output=True, text=True, encoding="utf-8",
                                errors="replace", timeout=180)
        output = result.stdout + result.stderr
        assert result.returncode == 0 and "[error]" not in output.lower(), output
        return output

    run("config", "--add-xpkg", str(ROOT / PKG_FILE))
    global TARGET, NAMESPACE
    TARGET = under_test("sq", VERSION, home=str(home))
    NAMESPACE = TARGET.split(":", 1)[0]
    yield home, env, run
    # A failed functional assertion must not leave an installed test package.
    if list((home / "data" / "xpkgs").glob("*-x-sq/*/sq" + SUFFIX)):
        run("remove", TARGET, "--yes", "--agent")


def installation(home):
    payload = home / "data" / "xpkgs" / f"{NAMESPACE}-x-sq" / VERSION
    assert payload.is_relative_to(home), "Payload must belong to the throwaway home"
    executable = payload / ("sq" + SUFFIX)
    assert executable.is_file(), "A successful install must contain the real sq payload"
    for name in ("LICENSE", "README.md", "CHANGELOG.md", "completions/sq.bash",
                 "completions/sq.fish", "completions/sq.zsh", "completions/sq.powershell",
                 "manpages/sq.1.gz", "skills/sq/SKILL.md"):
        assert (payload / name).is_file(), name
    for subos in ("current", "default"):
        shim = home / "subos" / subos / "bin" / ("sq" + SUFFIX)
        if shim.is_file():
            assert shim.absolute().is_relative_to(home), "Never use a host sq shim"
            return payload, executable, shim
    pytest.fail("The isolated subos must provide its own sq shim")


def query_csv(binary, tmp_path, env):
    tmp_path.mkdir(parents=True, exist_ok=True)
    source = tmp_path / "scores.csv"
    source.write_text("name,score\nAda,7\nGrace,21\nLinus,13\n", encoding="utf-8")
    isolated_env = dict(env, HOME=str(tmp_path), USERPROFILE=str(tmp_path),
                        XDG_CONFIG_HOME=str(tmp_path / "config"),
                        XDG_CACHE_HOME=str(tmp_path / "cache"),
                        APPDATA=str(tmp_path / "config"), LOCALAPPDATA=str(tmp_path / "cache"))
    config = tmp_path / "sq-config"

    def run(*args):
        result = subprocess.run([str(binary), "--config", str(config), "--no-progress", *args],
                                cwd=tmp_path, env=isolated_env, capture_output=True,
                                stdin=subprocess.DEVNULL, text=True, encoding="utf-8",
                                errors="replace", timeout=30)
        assert result.returncode == 0, result.stdout + result.stderr
        return result.stdout

    version = run("--version")
    assert "sq " in version and VERSION in version, version
    run("add", "--driver=csv", "--ingest.header", "--handle=@scores", str(source))
    output = run("--json", "--no-cache",
                 "@scores.data | where(.score >= 10) | .name, .score | order_by(.score-)")
    assert json.loads(output) == [{"name": "Grace", "score": 21}, {"name": "Linus", "score": 13}]
    assert (config / "sq.yml").is_file(), "sq config must stay in the temporary config directory"


def remove_and_assert_clean(home, run, payload, shim):
    run("remove", TARGET, "--yes", "--agent")
    assert not payload.exists(), "Uninstall must remove its payload"
    assert not shim.exists() and not shim.is_symlink(), "Uninstall must remove its isolated shim"
    registry = json.loads((shim.parent.parent / ".xlings.json").read_text(encoding="utf-8"))
    assert not (registry.get("workspace") or {}).get("sq"), "Uninstall must remove its xvm node"


class TestStatic:
    @pytest.mark.static
    def test_metadata(self):
        meta = parse_xpkg(PKG_FILE)
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_valid_xvm_node_kinds(meta)
        assert_no_typos(PKG_FILE)

    @pytest.mark.static
    def test_official_resources_and_autoupdate(self):
        run_lua(r'''
function import() end
assert(loadfile(arg[1]))()
assert(package.name == "sq" and package.spec == "2")
assert(package.repo == "https://github.com/neilotoole/sq")
assert(package.licenses[1] == "MIT" and package.programs[1] == "sq")
assert(package.xvm_enable and #package.archs == 2)
local expected = {
    linux = { os = "linux", ext = ".tar.gz", hashes = {
        x86_64 = "38d6bb91c0fafd15f99f4d84f5792804d5b44041696f929bdee1bd5ed76e4a28",
        aarch64 = "3a99e6b1ac6f2802ce620de453259b5fc9946f52c4b8ae13e93e0c9f2722dfcc",
    } },
    macosx = { os = "macos", ext = ".tar.gz", hashes = {
        x86_64 = "05aedd7ec6f321fc62945ba7fde83ae068f9af605813c871cb496b282660b383",
        aarch64 = "2fefea08a0005146cf85ed59c6625a9561b4ad85b25e06d6c63fbd2be1137e41",
    } },
    windows = { os = "windows", ext = ".zip", hashes = {
        x86_64 = "306e386aad133151ea6b3c8472673bcab69f008fd8a3d0d528353210a47f6de1",
    } },
}
local auto = package.extensions.autoupdate
assert(auto.source == package.repo .. "/releases" and auto.resources.CN == nil)
local count = 0
for platform, wanted in pairs(expected) do
    local entry = package.xpm[platform]["0.55.0"]
    assert(package.xpm[platform].latest.ref == "0.55.0")
    for arch, hash in pairs(wanted.hashes) do
        assert(entry.sha256[arch] == hash)
        local alias = arch == "aarch64" and "arm64" or "amd64"
        assert(entry.arch_alias[arch] == alias)
        local url = package.xpm[platform].source:gsub("%${version}", "0.55.0"):gsub("%${arch_alias}", alias)
        assert(url == package.repo .. "/releases/download/v0.55.0/sq-0.55.0-" .. wanted.os .. "-" .. alias .. wanted.ext)
        assert(auto.resources.GLOBAL.url[platform][arch]:gsub("%${tag}", "v0.55.0"):gsub("%${version}", "0.55.0") == url)
        count = count + 1
    end
    for arch in pairs(entry.sha256) do assert(wanted.hashes[arch]) end
    for arch in pairs(auto.resources.GLOBAL.url[platform]) do assert(wanted.hashes[arch]) end
end
assert(count == 5, "Windows arm64 is not an upstream build")
''')

    @pytest.mark.static
    def test_installed_requires_own_complete_payload(self):
        run_lua(r'''
function import() end
assert(loadfile(arg[1]))()
pkginfo = {install_dir = function() return "/isolated/sq" end}
payload = assert(loadfile("libs/payload.lua"))()
local files = {}
os.isfile = function(p) return files[p] == true end
os.iorun = function() error("Never probe a host sq") end
os.exec = os.iorun
for _, exe in ipairs({"sq", "sq.exe"}) do
    files = {}
    assert(not installed())
    files["/isolated/sq/" .. exe] = true
    assert(not installed())
    for _, f in ipairs({"LICENSE", "README.md", "CHANGELOG.md", "completions/sq.bash",
        "completions/sq.fish", "completions/sq.zsh", "completions/sq.powershell",
        "manpages/sq.1.gz", "skills/sq/SKILL.md"}) do files["/isolated/sq/" .. f] = true end
    assert(installed())
    files["/isolated/sq/" .. exe] = nil
    assert(not installed(), "Host sq cannot stand in for a missing payload")
end
''')


class TestIsolation:
    @pytest.mark.isolation
    def test_subos_compliance(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        source = (ROOT / PKG_FILE).read_text(encoding="utf-8")
        assert set(re.findall(r'import\("([^"]+)"\)', source)) == {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.xvm", "xim.pkgindex.payload",
        }
        assert not re.search(r'\b(?:path\.|os\.(?:host|curdir|execv|iorun)\(|is_host\(|raise\()', source)
        assert "system.exec" not in source and "os.exec" not in source


class TestIndex:
    @pytest.mark.index
    def test_register_and_search(self, isolated_xlings):
        _, _, run = isolated_xlings
        assert "sq" in run("search", under_test("sq", home=str(isolated_xlings[0])), "--agent")


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install_query_reinstall_uninstall(self, isolated_xlings, tmp_path):
        home, env, run = isolated_xlings
        run("install", TARGET, "--yes", "--agent")
        payload, executable, shim = installation(home)
        query_csv(executable, tmp_path / "payload", env)
        query_csv(shim, tmp_path / "shim", env)
        run("install", TARGET, "--yes", "--agent")
        query_csv(shim, tmp_path / "reinstall", env)
        remove_and_assert_clean(home, run, payload, shim)


class TestVerify:
    @pytest.mark.verify
    def test_isolated_shim_filters_projects_and_sorts_csv(self, isolated_xlings, tmp_path):
        home, env, run = isolated_xlings
        run("install", TARGET, "--yes", "--agent")
        payload, _, shim = installation(home)
        query_csv(shim, tmp_path / "verify", env)
        remove_and_assert_clean(home, run, payload, shim)
