"""McFly recipe contracts and opt-in, history-safe consumer smoke tests."""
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
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG_FILE = "pkgs/m/mcfly.lua"
VERSION = "0.9.4"
REPO = Path(__file__).resolve().parents[2]


@pytest.mark.static
def test_metadata():
    meta = parse_xpkg(PKG_FILE)
    assert_required_fields(meta)
    assert_valid_spec(meta)
    assert_valid_type(meta)
    assert_config_registers_package_name(meta)
    assert_valid_xvm_node_kinds(meta)
    assert_no_typos(PKG_FILE)
    assert meta.spec == "2"
    assert meta.programs == ["mcfly"]
    assert set(meta.platforms) == {"linux", "windows"}


@pytest.mark.static
def test_complete_resource_and_update_matrix():
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter unavailable")
    subprocess.run(
        [lua, "-", PKG_FILE, VERSION],
        input='''
import = function() end
dofile(arg[1])
local version = arg[2]
local expected = {
    linux = { "x86_64", "aarch64" },
    windows = { "x86_64" },
}
local auto = package.extensions.autoupdate
assert(auto.source == "https://github.com/cantino/mcfly/releases")
assert(not auto.resources.CN)
assert(not package.xpm.linux.deps)
assert(package.xpm.windows.deps.runtime[1] == "xim:vcruntime")
assert(package.xpm.macosx == nil, "upstream ships no macOS ARM64 build")
local count = 0
for platform, arches in pairs(expected) do
    local section = assert(package.xpm[platform])
    assert(section.latest.ref == version)
    local hashes = assert(section[version].sha256)
    local urls = assert(auto.resources.GLOBAL.url[platform])
    local archset = {}
    for _, arch in ipairs(arches) do
        archset[arch] = true
        local hash = assert(hashes[arch])
        assert(#hash == 64 and hash:match("^%x+$"))
        local runtime = section.source.GLOBAL:gsub("%${version}", version):gsub("%${arch}", arch)
        local update = assert(urls[arch]):gsub("%${tag}", "v" .. version)
        assert(runtime == update, platform .. "/" .. arch)
        count = count + 1
    end
    for arch in pairs(hashes) do assert(archset[arch]) end
    for arch in pairs(urls) do assert(archset[arch]) end
end
assert(count == 3)
''',
        text=True,
        capture_output=True,
        check=True,
        cwd=REPO,
    )


@pytest.mark.isolation
@pytest.mark.parametrize("assertion", [
    assert_no_bashrc_modification,
    assert_no_direct_path_modification,
    assert_no_direct_pkg_manager,
    assert_no_exec_xvm,
    assert_uses_new_api,
])
def test_isolation(assertion):
    assertion(PKG_FILE)


@pytest.mark.index
def test_index_registration():
    assert_xim_add_succeeds(PKG_FILE)


@pytest.mark.lifecycle
def test_install():
    assert_install_succeeds(under_test("mcfly", VERSION), timeout=180)


def _shim():
    suffix = ".exe" if os.name == "nt" else ""
    root = Path(xlings_home()) / "subos"
    for subos in (os.environ.get("XLINGS_TEST_SUBOS", "current"), "default"):
        shim = root / subos / "bin" / ("mcfly" + suffix)
        if shim.is_file():
            return shim
    pytest.fail(f"McFly shim missing under {root}")


def _run(args, tmp_path):
    home = tmp_path / "home"
    home.mkdir()
    # Windows Known Folder lookup verifies these conventional profile directories.
    for directory in ("AppData/Roaming", "AppData/Local"):
        (home / directory).mkdir(parents=True)
    history = home / "history"
    history.write_text("echo untouched-history\n", encoding="utf-8")
    profiles = [home / p for p in (".bashrc", ".zshrc", ".profile", ".config/fish/config.fish")]
    for profile in profiles:
        profile.parent.mkdir(parents=True, exist_ok=True)
        profile.write_text("# untouched shell profile\n", encoding="utf-8")
    before = {p.relative_to(home): p.read_bytes() for p in home.rglob("*") if p.is_file()}
    env = dict(os.environ, HOME=str(home), USERPROFILE=str(home), HISTFILE=str(history),
               XDG_DATA_HOME=str(home / "data"), XDG_CONFIG_HOME=str(home / "config"),
               XDG_CACHE_HOME=str(home / "cache"), APPDATA=str(home / "AppData/Roaming"),
               LOCALAPPDATA=str(home / "AppData/Local"))
    env.pop("MCFLY_HISTORY", None)
    env.pop("MCFLY_SESSION_ID", None)
    result = subprocess.run([str(_shim()), *args], env=env, stdin=subprocess.DEVNULL,
                            capture_output=True, text=True, encoding="utf-8", timeout=15)
    assert result.returncode == 0, result.stdout + result.stderr
    after = {p.relative_to(home): p.read_bytes() for p in home.rglob("*") if p.is_file()}
    assert after == before, "Noninteractive McFly smoke changed profiles/history or created a database"
    return result.stdout


@pytest.mark.verify
def test_version(tmp_path):
    assert f"mcfly {VERSION}" in _run(["--version"], tmp_path)


@pytest.mark.verify
@pytest.mark.parametrize("shell,marker", [
    ("bash", "MCFLY_SESSION_ID"),
    ("zsh", "MCFLY_SESSION_ID"),
    ("fish", "MCFLY_SESSION_ID"),
])
def test_opt_in_shell_init(shell, marker, tmp_path):
    script = _run(["init", shell], tmp_path)
    assert marker in script
    assert "mcfly" in script
    assert len(script) > 100
    bash = shutil.which("bash")
    if os.name == "nt":
        # System32/bash.exe launches WSL, not a Windows Bash interpreter.
        git = shutil.which("git")
        git_bash = Path(git).resolve().parents[1] / "bin/bash.exe" if git else None
        bash = str(git_bash) if git_bash and git_bash.is_file() else None
    if shell == "bash" and bash:
        subprocess.run([bash, "-n"], input=script, text=True, check=True, timeout=5)
