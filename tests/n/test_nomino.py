"""Nomino's verified raw-binary matrix, isolation, and batch-renaming behavior."""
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

PKG = "nomino"
PKG_FILE = "pkgs/n/nomino.lua"
ROOT = Path(__file__).resolve().parents[2]
SUPPORTED = {("linux", "x86_64"), ("macosx", "arm64"), ("windows", "x86_64")}
NATIVE = pytest.mark.skipif(
    (current_platform(), current_arch()) not in SUPPORTED,
    reason="No verified upstream Nomino binary for this platform/architecture",
)


def run_lua(source):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    assert lua, "Lua is required to evaluate V2 resource declarations"
    result = subprocess.run(
        [lua, "-", PKG_FILE], input=source, cwd=ROOT, text=True,
        capture_output=True, timeout=10,
    )
    assert result.returncode == 0, result.stdout + result.stderr


def executable():
    suffix = ".exe" if os.name == "nt" else ""
    subos = os.environ.get("XLINGS_TEST_SUBOS")
    for name in ([subos] if subos else ["current", "default"]):
        binary = Path(xlings_home()) / "subos" / name / "bin" / (PKG + suffix)
        if binary.is_file():
            return str(binary)
    pytest.fail("Installed Nomino shim is missing")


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
        assert meta.spec == "2"
        assert meta.programs == [PKG]
        assert meta.has_installed and meta.has_install and meta.has_uninstall

    @pytest.mark.static
    def test_authoritative_assets_and_architectures(self):
        run_lua('''
function import() end
assert(loadfile(arg[1]))()
local expected = {
    linux = {arch="x86_64", asset="nomino-linux-64bit",
             hash="12c89f5c59f35d97f5d686daa5dfe87a852c51468797af7dc61a0b19f9af6976"},
    macosx = {arch="aarch64", asset="nomino-macos-64bit",
              hash="e67257bb8877ddb079269016ca5161d6a09dd74d9ef239dc319b1b3a350b05fb"},
    windows = {arch="x86_64", asset="nomino-windows-64bit.exe",
               hash="ea77b987adb4d802983ed73ada32e026cf92f8dfde23a35e2cc547e622b283b8"},
}
assert(package.repo == "https://github.com/yaa110/nomino")
for platform, wanted in pairs(expected) do
    local p = assert(package.xpm[platform])
    assert(p.latest.ref == "1.6.4")
    assert(p.source:gsub("%${version}", "1.6.4") ==
           "https://github.com/yaa110/nomino/releases/download/v1.6.4/" .. wanted.asset)
    local hashes = assert(p["1.6.4"].sha256)
    assert(hashes[wanted.arch] == wanted.hash)
    local count = 0
    for arch in pairs(hashes) do
        assert(arch == wanted.arch, "Do not infer architecture from the generic 64bit name")
        count = count + 1
    end
    assert(count == 1)
end
assert(package.xpm.linux.deps.runtime[1] == "xim:glibc@>=2.39")
assert(package.xpm.linux.deps.runtime[2] == "xim:gcc-runtime@15.1.0")
assert(package.xpm.windows.deps.runtime[1] == "xim:vcruntime")
assert(package.xpm.macosx.deps == nil)
''')

    @pytest.mark.static
    def test_windows_payload_requires_complete_runtime(self):
        run_lua('''
function import() end
assert(loadfile(arg[1]))()
pkginfo = {
    install_dir = function() return "/pkg" end,
    dep_install_dir = function(dep)
        assert(dep == "xim:vcruntime")
        return "/crt"
    end,
}
local dlls = {"/crt/bin/vcruntime140.dll", "/crt/bin/msvcp140.dll"}
fs = {files = function(dir)
    assert(dir == "/crt/bin")
    return dlls
end}
local files = {}
os.isfile = function(p) return files[p] == true end
assert(not installed())
files["/pkg/nomino.exe"] = true
assert(not installed(), "A bare Windows executable is not a usable installation")
files["/pkg/vcruntime140.dll"] = true
assert(not installed(), "Every runtime DLL must be present, not just one")
files["/pkg/msvcp140.dll"] = true
assert(installed())
dlls = {}
assert(not installed(), "An empty dependency inventory must not pass")
files = {["/pkg/nomino"] = true}
assert(installed())
''')


class TestIsolation:
    @pytest.mark.isolation
    def test_subos_boundaries(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        source = (ROOT / PKG_FILE).read_text(encoding="utf-8")
        assert all(module.startswith("xim.libxpkg.") for module in
                   re.findall(r'import\("([^"]+)"\)', source))
        assert not re.search(r'\b(?:path\.|is_host\(|os\.(?:host|curdir|execv)\(|raise\()', source)
        assert 'pkginfo.dep_install_dir("xim:vcruntime")' in source
        assert 'fs.files(crt .. "/bin")' in source
        assert 'os.cp(dll, dir)' in source
        assert 'xvm.remove("nomino")' in source


class TestIndex:
    @pytest.mark.index
    def test_register(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    @NATIVE
    def test_install(self):
        assert_install_succeeds(under_test(PKG, "1.6.4"))
        assert Path(executable()).is_file()


class TestVerify:
    @pytest.mark.verify
    @NATIVE
    def test_version(self):
        result = subprocess.run([executable(), "--version"], text=True,
                                capture_output=True, timeout=10)
        assert result.returncode == 0, result.stdout + result.stderr
        assert "nomino 1.6.4" in result.stdout

    @pytest.mark.verify
    @NATIVE
    def test_batch_rename(self, tmp_path):
        before = tmp_path / "before.txt"
        before.write_text("preserved payload", encoding="utf-8")
        result = subprocess.run(
            [executable(), "--dir", str(tmp_path), "--regex", r"^before\.txt$", "after"],
            text=True, capture_output=True, timeout=10,
        )
        assert result.returncode == 0, result.stdout + result.stderr
        assert not before.exists()
        assert (tmp_path / "after.txt").read_text(encoding="utf-8") == "preserved payload"
