"""PicoClaw CLI packaging and credential-free offline skill inspection."""
import os
from pathlib import Path
import re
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
from tests.lib.platform_utils import current_arch, current_platform, under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "picoclaw"
PKG_FILE = "pkgs/p/picoclaw.lua"
VERSION = "0.3.1"
REPO = Path(__file__).resolve().parents[2]
NATIVE = pytest.mark.skipif(
    current_platform() not in {"linux", "macosx", "windows"}
    or current_arch() not in {"x86_64", "arm64"},
    reason="Official PicoClaw assets cover x86_64 and aarch64 on Linux, macOS and Windows",
)


def _lua(script, *args):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter unavailable")
    result = subprocess.run(
        [lua, "-", PKG_FILE, *map(str, args)], input=script, text=True,
        capture_output=True, cwd=REPO, timeout=20,
    )
    assert result.returncode == 0, result.stdout + result.stderr


class TestStatic:
    @pytest.mark.static
    def test_metadata(self):
        meta = parse_xpkg(PKG_FILE)
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert meta.spec == "2"
        assert_valid_type(meta)
        assert_valid_xvm_node_kinds(meta)
        assert_config_registers_package_name(meta)
        assert_no_typos(PKG_FILE)

    @pytest.mark.static
    def test_official_resources_and_autoupdate_agree(self):
        _lua(r'''
import = function() end
assert(loadfile(arg[1]))()
local auto = package.extensions.autoupdate
assert(auto.source == "https://github.com/sipeed/picoclaw/releases")
assert(not auto.resources.CN)
assert(#package.programs == 1 and package.programs[1] == "picoclaw")
for platform, upstream in pairs({linux = "Linux", macosx = "Darwin", windows = "Windows"}) do
    local p = assert(package.xpm[platform])
    local version = assert(p.latest.ref)
    local entry = assert(p[version])
    assert(not p.deps, "standalone upstream binaries need no runtime dependencies")
    for arch, alias in pairs({x86_64 = "x86_64", aarch64 = "arm64"}) do
        assert(entry.arch_alias[arch] == alias)
        local hash = assert(entry.sha256[arch])
        assert(#hash == 64 and hash:match("^%x+$"))
        local url = p.source:gsub("%${version}", version):gsub("%${arch_alias}", alias)
        local expected = "https://github.com/sipeed/picoclaw/releases/download/v" .. version
            .. "/picoclaw_" .. upstream .. "_" .. alias .. (platform == "windows" and ".zip" or ".tar.gz")
        assert(url == expected)
        local update = assert(auto.resources.GLOBAL.url[platform][arch])
        assert(update:gsub("%${tag}", "v" .. version) == url)
    end
end
''')

    @pytest.mark.static
    @pytest.mark.parametrize("windows", [False, True])
    def test_installed_requires_cli_and_documentation(self, tmp_path, windows):
        executable = "picoclaw.exe" if windows else "picoclaw"
        for name in ("LICENSE", "README.md", executable):
            (tmp_path / name).write_text("fixture", encoding="utf-8")
        _lua(r'''
import = function() end
payload = assert(loadfile("libs/payload.lua"))()
assert(loadfile(arg[1]))()
pkginfo = {install_dir = function() return arg[2] end}
local getenv = os.getenv
os.getenv = function(k) if k == "OS" then return arg[3] end return getenv(k) end
os.isfile = function(p)
    local f = io.open(p, "rb")
    if not f then return false end
    f:close()
    return true
end
assert(installed())
for _, name in ipairs({arg[4], "LICENSE", "README.md"}) do
    local path = arg[2] .. "/" .. name
    assert(os.rename(path, path .. ".hidden"))
    assert(not installed(), "missing " .. name .. " must not be accepted")
    assert(os.rename(path .. ".hidden", path))
end
''', tmp_path, "Windows_NT" if windows else "Linux", executable)


class TestIsolation:
    @pytest.mark.isolation
    def test_no_host_modifications_or_private_runtime(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        source = (REPO / PKG_FILE).read_text(encoding="utf-8")
        imports = re.findall(r'import\("([^"]+)"\)', source)
        assert all(i.startswith("xim.libxpkg.") or i in {
            "xim.pkgindex.payload", "xim.pkgindex.shell",
        } for i in imports)
        assert not re.search(r"\b(?:path\.|os\.host\(|is_host\(|raise\(|try\s*\{)", source)


class TestIndex:
    @pytest.mark.index
    def test_register_in_isolated_home(self, tmp_path, monkeypatch):
        monkeypatch.setenv("XLINGS_HOME", str(tmp_path))
        for index in ("xim-pkgindex", "xim-pkgindex-local"):
            shutil.copytree(REPO / "libs", tmp_path / "data" / index / "libs")
        assert_xim_add_succeeds(PKG_FILE)
        assert (tmp_path / "data/xim-pkgindex-local/pkgs/p/picoclaw.lua").is_file()


class TestLifecycle:
    @NATIVE
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test(PKG, os.environ.get("XLINGS_TEST_VERSION", VERSION)), timeout=240)


class TestVerify:
    @NATIVE
    @pytest.mark.verify
    def test_cli_only_payload_and_offline_skill_inspection(self, tmp_path):
        home = Path(xlings_home())
        version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        namespace = under_test(PKG).split(":", 1)[0]
        root = home / "data/xpkgs" / (namespace + "-x-picoclaw") / version
        suffix = ".exe" if os.name == "nt" else ""
        assert (root / ("picoclaw" + suffix)).is_file(), "CLI payload is missing"
        assert (root / "LICENSE").is_file()
        assert (root / "README.md").is_file()
        assert not (root / ("picoclaw-launcher" + suffix)).exists(), "CLI package must exclude the web launcher"
        command = next((home / "subos" / subos / "bin" / ("picoclaw" + suffix)
                        for subos in ("current", "default")
                        if (home / "subos" / subos / "bin" / ("picoclaw" + suffix)).exists()), None)
        assert command is not None, "PicoClaw xvm shim is missing"
        app_home = tmp_path / "picoclaw-home"
        skill = app_home / "workspace/skills/xim-offline/SKILL.md"
        skill.parent.mkdir(parents=True)
        skill.write_text(
            "---\nname: xim-offline\ndescription: Offline package validation fixture\n---\n"
            "# Offline skill\npicoclaw-safe-offline-fixture\n", encoding="utf-8",
        )
        before = {p.relative_to(tmp_path): p.read_bytes() for p in tmp_path.rglob("*") if p.is_file()}
        env = {k: v for k, v in os.environ.items() if not k.startswith("PICOCLAW_")}
        env.update(HOME=str(tmp_path), USERPROFILE=str(tmp_path),
                   PICOCLAW_HOME=str(app_home), PICOCLAW_CONFIG=str(app_home / "config.json"),
                   NO_COLOR="1")
        for args, expected in (
            (["version"], "picoclaw " + version),
            (["--help"], "Manage skills"),
            (["status"], "Workspace:"),
            (["skills", "list"], "xim-offline (workspace)"),
            (["skills", "show", "xim-offline"], "picoclaw-safe-offline-fixture"),
        ):
            result = subprocess.run(
                [str(command), *args], cwd=tmp_path, env=env, stdin=subprocess.DEVNULL,
                capture_output=True, text=True, encoding="utf-8", timeout=20,
            )
            assert result.returncode == 0, result.stdout + result.stderr
            assert expected in result.stdout, result.stdout + result.stderr
        after = {p.relative_to(tmp_path): p.read_bytes() for p in tmp_path.rglob("*") if p.is_file()}
        assert after == before, "read-only commands must not initialize config, credentials or workspace files"
