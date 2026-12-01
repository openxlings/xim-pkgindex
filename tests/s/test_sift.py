"""sift official resources, isolated lifecycle, and deterministic text search."""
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

PKG = "sift"
PKG_FILE = "pkgs/s/sift.lua"
ROOT = Path(__file__).resolve().parents[2]
VERSION = "0.9.2"


def run_xlings(*args):
    suffix = ".exe" if os.name == "nt" else ""
    binary = Path(xlings_home()) / "bin" / ("xlings" + suffix)
    command = str(binary) if binary.is_file() else shutil.which("xlings")
    assert command, "xlings is required for index and lifecycle checks"
    result = subprocess.run([command, *args], capture_output=True, text=True,
                            encoding="utf-8", errors="replace", timeout=180)
    output = result.stdout + result.stderr
    assert result.returncode == 0 and "[error]" not in output.lower(), output
    return output


def shim_path():
    suffix = ".exe" if os.name == "nt" else ""
    base = Path(xlings_home()) / "subos"
    subos = os.environ.get("XLINGS_TEST_SUBOS")
    for name in ([subos] if subos else ["current", "default"]):
        directory = base / name / "bin"
        if directory.is_dir():
            return directory / (PKG + suffix)
    pytest.fail("Missing active subos bin directory")


def assert_search(tmp_path):
    source = tmp_path / "sample.txt"
    source.write_text("ordinary line\nneedle alpha\nnot selected\nneedle beta\n", encoding="utf-8")
    command = [str(shim_path()), "--no-conf", "--no-color", "--no-filename", "--line-number"]
    found = subprocess.run([*command, "^needle ", str(source)], cwd=tmp_path,
                           capture_output=True, text=True, timeout=30)
    assert found.returncode == 0, found.stdout + found.stderr
    assert found.stdout.splitlines() == ["2:needle alpha", "4:needle beta"]
    assert not found.stderr, found.stderr
    missing = subprocess.run([*command, "absent-token", str(source)], cwd=tmp_path,
                             capture_output=True, text=True, timeout=30)
    assert missing.returncode == 1, missing.stdout + missing.stderr
    assert not missing.stdout and not missing.stderr


class TestStatic:
    @pytest.mark.static
    def test_metadata(self):
        meta = parse_xpkg(PKG_FILE)
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_valid_xvm_node_kinds(meta)
        assert_config_registers_package_name(meta)
        assert_no_typos(PKG_FILE)

    @pytest.mark.static
    def test_supported_resources(self):
        lua = shutil.which("lua5.4") or shutil.which("lua")
        assert lua, "Lua is required to evaluate the resource table"
        result = subprocess.run([lua, "-", PKG_FILE], cwd=ROOT, text=True,
                                capture_output=True, timeout=30, input=r'''
function import() end
assert(loadfile(arg[1]))()
assert(package.spec == "2" and package.name == "sift")
assert(package.xvm_enable and package.programs[1] == "sift")
assert(#package.archs == 2 and package.archs[1] == "x86_64" and package.archs[2] == "aarch64")
local targets = { linux = {"Linux", "tar.gz"}, macosx = {"Darwin", "tar.gz"}, windows = {"Windows", "zip"} }
for platform, target in pairs(targets) do
    local p = assert(package.xpm[platform])
    assert(p.latest.ref == "0.9.2")
    local entry = assert(p[p.latest.ref])
    for _, arch in ipairs(package.archs) do
        local alias = arch == "aarch64" and "arm64" or "x86_64"
        assert(entry.arch_alias[arch] == alias)
        local hash = assert(entry.sha256[arch])
        assert(#hash == 64 and hash:match("^[0-9a-f]+$"))
        local url = p.source:gsub("%${version}", p.latest.ref):gsub("%${arch_alias}", alias)
        assert(url == "https://github.com/svent/sift/releases/download/v0.9.2/sift_0.9.2_"
            .. target[1] .. "_" .. alias .. "." .. target[2])
    end
end
''')
        assert result.returncode == 0, result.stdout + result.stderr


class TestIsolation:
    @pytest.mark.isolation
    def test_subos_compliance(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        source = (ROOT / PKG_FILE).read_text()
        assert set(re.findall(r'import\("([^"]+)"\)', source)) == {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.xvm", "xim.pkgindex.payload",
        }
        assert not re.search(r'\b(?:path\.|os\.(?:host|curdir|execv)\(|is_host\(|raise\()', source)


class TestIndex:
    @pytest.mark.index
    def test_register_and_search(self):
        run_xlings("config", "--add-xpkg", str(ROOT / PKG_FILE))
        assert PKG in run_xlings("search", under_test(PKG), "--agent")


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install_reinstall_and_uninstall(self, tmp_path):
        target = under_test(PKG, os.environ.get("XLINGS_TEST_VERSION", VERSION))
        run_xlings("install", target, "--yes", "--agent")
        shim = shim_path()
        assert shim.is_file()
        exe = "sift.exe" if os.name == "nt" else "sift"
        payloads = [p for p in (Path(xlings_home()) / "data" / "xpkgs").glob("*-x-sift/*")
                    if (p / exe).is_file()]
        assert payloads, "Install must produce an actual executable, not just a shim"
        for directory in payloads:
            assert (directory / "LICENSE").is_file()
            assert (directory / "README.md").is_file()
        assert_search(tmp_path)
        run_xlings("install", target, "--yes", "--agent")
        assert_search(tmp_path)
        run_xlings("remove", target, "--yes", "--agent")
        assert not shim.exists() and not shim.is_symlink()
        assert all(not p.exists() for p in payloads)
        registry = json.loads((shim.parent.parent / ".xlings.json").read_text(encoding="utf-8"))
        assert not (registry.get("workspace") or {}).get(PKG)
        run_xlings("install", target, "--yes", "--agent")
        assert_search(tmp_path)


class TestVerify:
    @pytest.mark.verify
    def test_version_and_search(self, tmp_path):
        result = subprocess.run([str(shim_path()), "--version"], capture_output=True,
                                text=True, timeout=30)
        assert result.returncode == 0, result.stdout + result.stderr
        version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        assert f"sift {version} (" in result.stdout
        assert_search(tmp_path)
