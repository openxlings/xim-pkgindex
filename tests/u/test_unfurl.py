"""unfurl package metadata, isolation, lifecycle, and offline URL parsing."""
import json
import os
from pathlib import Path
import re
import shutil
import subprocess

import pytest

from tests.lib.assertions import (
    assert_config_registers_package_name, assert_no_bashrc_modification,
    assert_no_direct_path_modification, assert_no_direct_pkg_manager,
    assert_no_exec_xvm, assert_no_typos, assert_required_fields,
    assert_uses_new_api, assert_valid_spec, assert_valid_type,
    assert_valid_xvm_node_kinds, assert_xvm_registered,
)
from tests.lib.platform_utils import under_test, xlings_home, xpkgs_dir
from tests.lib.xpkg_parser import parse_xpkg

PKG = "unfurl"
PKG_FILE = "pkgs/u/unfurl.lua"
VERSION = "0.4.3"
ROOT = Path(__file__).resolve().parents[2]


def _xlings(*args):
    assert os.environ.get("XLINGS_HOME"), "Set an isolated XLINGS_HOME"
    home = Path(xlings_home())
    suffix = ".exe" if os.name == "nt" else ""
    binary = home / "bin" / ("xlings" + suffix)
    command = str(binary) if binary.is_file() else shutil.which("xlings")
    assert command, "xlings is required"

    env = {key: value for key, value in os.environ.items()
           if not key.startswith("XLINGS_") and key not in {
               "HOME", "USERPROFILE", "APPDATA", "LOCALAPPDATA",
               "XDG_CONFIG_HOME", "XDG_CACHE_HOME", "XDG_DATA_HOME",
           }}
    env.update(XLINGS_HOME=str(home), HOME=str(home), USERPROFILE=str(home),
               APPDATA=str(home / "appdata"), LOCALAPPDATA=str(home / "localappdata"),
               XDG_CONFIG_HOME=str(home / "config"),
               XDG_CACHE_HOME=str(home / "cache"), XDG_DATA_HOME=str(home / "data"))
    result = subprocess.run([command, *args], env=env, capture_output=True, text=True,
                            encoding="utf-8", errors="replace", timeout=180)
    output = result.stdout + result.stderr
    assert result.returncode == 0 and "[error]" not in output.lower(), output
    return output


def _installed_payload():
    version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
    for name in ("unfurl", "unfurl.exe"):
        matches = list(Path(xpkgs_dir()).glob(f"*-x-{PKG}/{version}/{name}"))
        if matches:
            assert len(matches) == 1, matches
            return matches[0]
    pytest.fail("The installed unfurl payload is missing")


def _shim():
    subos = os.environ.get("XLINGS_TEST_SUBOS")
    names = ([subos] if subos else []) + ["current", "default"]
    for name in dict.fromkeys(names):
        for exe in ("unfurl", "unfurl.exe"):
            path = Path(xlings_home()) / "subos" / name / "bin" / exe
            if path.is_file() or path.is_symlink():
                return path
    pytest.fail("The unfurl xvm shim was not created")


def _run_unfurl(program, tmp_path, args=(), stdin=""): 
    env = {key: os.environ[key] for key in (
        "PATH", "SystemRoot", "SYSTEMROOT", "COMSPEC", "PATHEXT",
    ) if key in os.environ}
    env.update(HOME=str(tmp_path), USERPROFILE=str(tmp_path),
               XLINGS_HOME=xlings_home(),
               XDG_CONFIG_HOME=str(tmp_path / "config"),
               XDG_CACHE_HOME=str(tmp_path / "cache"),
               XDG_DATA_HOME=str(tmp_path / "data"),
               APPDATA=str(tmp_path / "appdata"),
               LOCALAPPDATA=str(tmp_path / "localappdata"),
               TMPDIR=str(tmp_path), TEMP=str(tmp_path), TMP=str(tmp_path))
    return subprocess.run([str(program), *args], input=stdin, cwd=tmp_path,
                          env=env, capture_output=True, text=True, timeout=20)


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_metadata(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert meta.spec == "2"
        assert_valid_type(meta)
        assert_valid_xvm_node_kinds(meta)
        assert_config_registers_package_name(meta)
        assert_no_typos(PKG_FILE)
        assert meta.programs == [PKG]
        assert set(meta.platforms) == {"linux", "macosx", "windows"}

    @pytest.mark.static
    def test_release_matrix(self):
        lua = shutil.which("lua5.4") or shutil.which("lua")
        if not lua:
            pytest.skip("Lua interpreter unavailable")
        subprocess.run([lua, "-", PKG_FILE, VERSION], input='''
import = function() end
dofile(arg[1])
local auto = package.extensions.autoupdate
assert(auto.source == package.repo .. "/releases")
assert(auto.resources.GLOBAL.required == true and auto.resources.CN == nil)
for _, platform in ipairs({"linux", "macosx", "windows"}) do
    local section = package.xpm[platform]
    assert(section.latest.ref == arg[2] and section.deps == nil)
    local entry = section[arg[2]]
    assert(entry.arch_alias.x86_64 == "amd64")
    local hash = assert(entry.sha256.x86_64)
    assert(#hash == 64 and hash:match("^%x+$"))
    local url = section.source:gsub("%${version}", arg[2])
        :gsub("%${arch_alias}", entry.arch_alias.x86_64)
    local update = auto.resources.GLOBAL.url[platform].x86_64
        :gsub("%${tag}", "v" .. arg[2]):gsub("%${version}", arg[2])
    assert(url == update)
    for arch in pairs(entry.sha256) do assert(arch == "x86_64") end
end
''', capture_output=True, text=True, check=True, cwd=ROOT)


class TestIsolation:
    @pytest.mark.isolation
    def test_isolated_hooks(self, meta):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        assert set(meta.imports) <= {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.xvm",
            "xim.pkgindex.payload", "xim.pkgindex.shell",
        }
        assert not re.search(r"\b(?:path\.|is_host\(|os\.host\(|raise\()", meta.raw_content)


class TestIndex:
    @pytest.mark.index
    def test_register_and_search(self):
        _xlings("config", "--add-xpkg", str(ROOT / PKG_FILE))
        assert PKG in _xlings("search", under_test(PKG), "--agent")


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install_and_clean_uninstall(self):
        version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        target = under_test(PKG, version)
        _xlings("install", target, "-y", "--agent")
        binary = _installed_payload()
        assert binary.stat().st_size > 0
        route = _shim()
        assert "unfurl" in _xlings("list", PKG, "--agent").lower()

        _xlings("remove", target, "-y", "--agent")
        assert not route.exists() and not route.is_symlink()
        assert not binary.parent.exists()
        registry = json.loads((route.parent.parent / ".xlings.json").read_text(encoding="utf-8"))
        assert not (registry.get("workspace") or {}).get(PKG)

        # Keep the package installed for offline functional checks and harness cleanup.
        _xlings("install", target, "-y", "--agent")
        _installed_payload()
        _shim()


class TestVerify:
    @pytest.mark.verify
    def test_offline_url_modes_from_stdin(self, tmp_path):
        program = _shim()
        urls = (
            "https://sub.example.com/users?id=123&name=Sam&copy=123\n"
            "http://example.net/about#contact\n"
        )
        ordered_expected = {
            "domains": "sub.example.com\nexample.net\n",
            "paths": "/users\n/about\n",
        }
        unordered_expected = {
            "keys": ["copy", "id", "name"],
            "values": ["123", "123", "Sam"],
            "keypairs": ["copy=123", "id=123", "name=Sam"],
        }
        for mode, output in ordered_expected.items():
            result = _run_unfurl(program, tmp_path, (mode,), urls)
            assert result.returncode == 0, result.stdout + result.stderr
            assert result.stdout == output
        for mode, lines in unordered_expected.items():
            result = _run_unfurl(program, tmp_path, (mode,), urls)
            assert result.returncode == 0, result.stdout + result.stderr
            assert sorted(result.stdout.splitlines()) == lines

    @pytest.mark.verify
    def test_help_and_xvm_registration(self, tmp_path):
        program = _shim()
        result = _run_unfurl(program, tmp_path, ("-h",))
        help_text = result.stdout + result.stderr
        assert result.returncode == 0, help_text
        assert "Usage:" in help_text and "domains" in help_text and "keypairs" in help_text
        assert_xvm_registered(PKG)
