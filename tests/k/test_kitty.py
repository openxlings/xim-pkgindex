"""Kitty release resources, isolation and executable verification."""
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
    assert_xvm_registered,
)
from tests.lib.platform_utils import under_test, xlings_home, xpkgs_dir
from tests.lib.xpkg_parser import parse_xpkg

PKG = "kitty"
PKG_FILE = "pkgs/k/kitty.lua"
VERSION = "0.51.1"
REPO = Path(__file__).resolve().parents[2]


def _run_xlings(*args, timeout=180):
    suffix = ".exe" if os.name == "nt" else ""
    binary = Path(xlings_home()) / "bin" / ("xlings" + suffix)
    command = str(binary) if binary.is_file() else shutil.which("xlings")
    assert command, "xlings is required for index and lifecycle checks"
    result = subprocess.run(
        [command, *args], capture_output=True, text=True, encoding="utf-8",
        errors="replace", timeout=timeout,
    )
    output = result.stdout + result.stderr
    assert result.returncode == 0 and "[error]" not in output.lower(), output
    return output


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
        assert_no_typos(PKG_FILE)
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)
        assert meta.programs == ["kitty", "kitten"]

    @pytest.mark.static
    def test_official_release_matrix(self):
        lua = shutil.which("lua5.4") or shutil.which("lua")
        if not lua:
            pytest.skip("Lua interpreter is unavailable")
        result = subprocess.run(
            [lua, "-", str(REPO / PKG_FILE)],
            input='''
import = function() end
dofile(arg[1])
local p = package
assert(p.name == "kitty")
assert(p.xpm.linux.latest.ref == "0.51.1")
assert(p.xpm.macosx.latest.ref == "0.51.1")
assert(p.xpm.windows == nil)
local linux = p.xpm.linux["0.51.1"]
assert(linux.arch_alias.x86_64 == "x86_64")
assert(linux.arch_alias.aarch64 == "arm64")
assert(linux.sha256.x86_64 == "d309be978f017dbdcccae175d281092fefe7c8bc64478fa620581604ab0b53c0")
assert(linux.sha256.aarch64 == "9c3e8e38a5068c511e3a94e065cbd2c5af4922d76d2d205d5084018e8572648d")
local mac = p.xpm.macosx["0.51.1"]
assert(mac.sha256 == "7a1c492103d7e5ff825351bdda1833bdf6f95d33da9e1ae22e52f61cc5ec013e")
local auto = p.extensions.autoupdate
assert(auto.source == p.repo .. "/releases")
assert(auto.resources.GLOBAL.required == true)
assert(auto.resources.GLOBAL.url.linux.x86_64 == "https://github.com/kovidgoyal/kitty/releases/download/${tag}/kitty-${version}-x86_64.txz")
assert(auto.resources.GLOBAL.url.linux.aarch64 == "https://github.com/kovidgoyal/kitty/releases/download/${tag}/kitty-${version}-arm64.txz")
assert(auto.resources.GLOBAL.url.macosx == "https://github.com/kovidgoyal/kitty/releases/download/${tag}/kitty-${version}.dmg")
''',
            text=True,
            capture_output=True,
            timeout=15,
        )
        assert result.returncode == 0, result.stdout + result.stderr


class TestIsolation:
    @pytest.mark.isolation
    def test_subos_policy(self, meta):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        imports = set(re.findall(r'import\("([^"]+)"\)', meta.raw_content))
        assert imports <= {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.pkgindex.shell",
            "xim.libxpkg.xvm", "xim.pkgindex.payload",
        }
        assert not re.search(
            r'\b(?:path\.|is_host\(|os\.(?:host|arch|curdir|execv)\(|raise\()',
            meta.raw_content,
        )


class TestIndex:
    @pytest.mark.index
    def test_register_and_search(self):
        _run_xlings("config", "--add-xpkg", str(REPO / PKG_FILE), "--agent", timeout=45)
        assert PKG in _run_xlings("search", PKG, "--agent")


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        output = _run_xlings("install", under_test(PKG, version), "-y", "--agent", timeout=900)
        assert "installed" in output.lower(), output


class TestVerify:
    def _run(self, command, *args):
        subos = Path(xlings_home()) / "subos"
        bindir = subos / os.environ.get("XLINGS_TEST_SUBOS", "current") / "bin"
        if not bindir.is_dir():
            bindir = subos / "default" / "bin"
        shim = bindir / (command + (".exe" if os.name == "nt" else ""))
        assert shim.is_file(), f"Missing {command} shim: {shim}"
        result = subprocess.run(
            [str(shim), *args], capture_output=True, text=True,
            encoding="utf-8", errors="replace", timeout=45,
        )
        assert result.returncode == 0, result.stdout + result.stderr
        return result.stdout + result.stderr

    @pytest.mark.verify
    def test_version_and_payload(self):
        version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        assert version in self._run("kitty", "--version")
        self._run("kitten", "--version")
        roots = list(Path(xpkgs_dir()).glob(f"*-x-kitty/{version}"))
        assert any(
            (root / "bin" / "kitty").is_file()
            and (root / "bin" / "kitten").is_file()
            or (root / "kitty.app/Contents/MacOS/kitty").is_file()
            and (root / "kitty.app/Contents/MacOS/kitten").is_file()
            for root in roots
        ), roots
        assert_xvm_registered(PKG)
