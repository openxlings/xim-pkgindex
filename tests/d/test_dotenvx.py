"""dotenvx standalone resources, isolation and offline environment injection."""
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys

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

PKG = "dotenvx"
PKG_FILE = "pkgs/d/dotenvx.lua"
VERSION = "2.38.2"
REPO = Path(__file__).resolve().parents[2]


def _run_xlings(*args, timeout=180):
    suffix = ".exe" if os.name == "nt" else ""
    binary = Path(xlings_home()) / "bin" / ("xlings" + suffix)
    command = str(binary) if binary.is_file() else shutil.which("xlings")
    assert command, "xlings is required for index and lifecycle checks"
    result = subprocess.run(
        [command, *args, "--agent"], capture_output=True, text=True,
        encoding="utf-8", errors="replace", timeout=timeout,
    )
    output = result.stdout + result.stderr
    assert result.returncode == 0 and "[error]" not in output.lower(), output
    return output


def _shim():
    subos = Path(xlings_home()) / "subos"
    bindir = subos / os.environ.get("XLINGS_TEST_SUBOS", "current") / "bin"
    if not bindir.is_dir():
        bindir = subos / "default" / "bin"
    shim = bindir / ("dotenvx.exe" if os.name == "nt" else "dotenvx")
    assert shim.is_file(), f"Missing dotenvx shim: {shim}"
    return shim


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

    @pytest.mark.static
    def test_version_pinned_resource_matrix(self, meta):
        assert set(meta.platforms) == {"linux", "macosx", "windows"}
        lua = shutil.which("lua5.4") or shutil.which("lua")
        if not lua:
            pytest.skip("Lua interpreter is unavailable")
        subprocess.run(
            [lua, "-", PKG_FILE, VERSION], input='''
import = function() end
dofile(arg[1])
local version = arg[2]
assert(package.archs[1] == "x86_64" and package.archs[2] == "aarch64")
assert(package.xvm_enable and package.programs[1] == "dotenvx")
for platform, upstream in pairs({linux="linux", macosx="darwin", windows="windows"}) do
    local p = assert(package.xpm[platform])
    assert(p.latest.ref == version and p.deps == nil)
    local v = assert(p[version])
    local arches = platform == "windows" and {"x86_64"} or package.archs
    local count = 0
    for _ in pairs(v.sha256) do count = count + 1 end
    assert(count == #arches)
    assert(v.sha256.aarch64 ~= nil or platform == "windows")
    for _, arch in ipairs(arches) do
        local alias = arch == "x86_64" and "amd64" or "arm64"
        assert(v.arch_alias[arch] == alias)
        local hash = assert(v.sha256[arch])
        assert(#hash == 64 and hash:match("^%x+$"))
        local url = p.source:gsub("%${version}", version)
            :gsub("%${arch_alias}", alias)
        local ext = platform == "windows" and "zip" or "tar.gz"
        assert(url == "https://github.com/dotenvx/dotenvx/releases/download/v"
            .. version .. "/dotenvx-" .. version .. "-" .. upstream .. "-" .. alias .. "." .. ext)
    end
end
''', text=True, capture_output=True, check=True, cwd=REPO, timeout=15,
        )


class TestIsolation:
    @pytest.mark.isolation
    def test_no_global_mutation(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)

    @pytest.mark.isolation
    def test_portable_runtime(self, meta):
        imports = set(re.findall(r'import\("([^"]+)"\)', meta.raw_content))
        assert imports <= {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.xvm",
            "xim.pkgindex.payload", "xim.pkgindex.shell",
        }
        assert not re.search(
            r'\b(?:path\.|is_host\(|os\.(?:host|arch|curdir|execv)\(|raise\()',
            meta.raw_content,
        )


class TestIndex:
    @pytest.mark.index
    def test_xim_add(self):
        _run_xlings("config", "--add-xpkg", str(REPO / PKG_FILE), timeout=45)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        _run_xlings("install", under_test(PKG), "--yes")


class TestVerify:
    @pytest.mark.verify
    def test_payload_and_registration(self):
        version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        roots = list(Path(xpkgs_dir()).glob(f"*-x-dotenvx/{version}"))
        exe = "dotenvx.exe" if os.name == "nt" else "dotenvx"
        assert any((root / exe).is_file() for root in roots), roots
        assert_xvm_registered(PKG)

    @pytest.mark.verify
    def test_version(self):
        result = subprocess.run(
            [str(_shim()), "--version"], capture_output=True, text=True,
            encoding="utf-8", check=True, timeout=30,
        )
        assert result.stdout.strip() == os.environ.get("XLINGS_TEST_VERSION", VERSION)

    @pytest.mark.verify
    def test_offline_env_injection_without_node(self, tmp_path):
        home = tmp_path / "home"
        home.mkdir()
        empty_path = tmp_path / "empty-bin"
        empty_path.mkdir()
        env_file = tmp_path / ".env"
        original = "DOTENVX_PACKAGE_SMOKE=offline-child-value\n"
        env_file.write_text(original, encoding="utf-8")
        parent_value = os.environ.get("DOTENVX_PACKAGE_SMOKE")
        env = dict(os.environ, HOME=str(home), USERPROFILE=str(home), PATH=str(empty_path))
        env.pop("DOTENVX_PACKAGE_SMOKE", None)
        child = "import json,os; print(json.dumps(os.environ['DOTENVX_PACKAGE_SMOKE']))"
        result = subprocess.run(
            [str(_shim()), "run", "--quiet", "-f", str(env_file), "--",
             sys.executable, "-c", child],
            cwd=tmp_path, env=env, capture_output=True, text=True,
            encoding="utf-8", check=True, timeout=30,
        )
        assert json.loads(result.stdout) == "offline-child-value"
        assert os.environ.get("DOTENVX_PACKAGE_SMOKE") == parent_value
        assert env_file.read_text(encoding="utf-8") == original
        assert not list(home.iterdir()), "dotenvx unexpectedly wrote user configuration"
        assert {p.name for p in tmp_path.iterdir()} == {"home", "empty-bin", ".env"}
