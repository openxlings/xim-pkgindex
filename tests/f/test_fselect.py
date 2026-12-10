"""Official fselect resources, isolation, registration and filesystem querying."""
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
    assert_no_exec_xvm,
    assert_no_typos,
    assert_required_fields,
    assert_uses_new_api,
    assert_valid_spec,
    assert_valid_type,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "fselect"
PKG_FILE = "pkgs/f/fselect.lua"
ROOT = Path(__file__).resolve().parents[2]


def run_xlings(*args):
    suffix = ".exe" if os.name == "nt" else ""
    native = Path(xlings_home()) / "bin" / ("xlings" + suffix)
    command = str(native) if native.is_file() else shutil.which("xlings")
    assert command, "xlings is required for native package checks"
    result = subprocess.run([command, *args], capture_output=True, text=True,
                            encoding="utf-8", errors="replace", timeout=180)
    output = result.stdout + result.stderr
    assert result.returncode == 0 and "[error]" not in output.lower(), output
    return output


def executable():
    suffix = ".exe" if os.name == "nt" else ""
    subos = os.environ.get("XLINGS_TEST_SUBOS")
    for name in ([subos] if subos else ["current", "default"]):
        binary = Path(xlings_home()) / "subos" / name / "bin" / (PKG + suffix)
        if binary.is_file():
            return str(binary)
    pytest.fail("Installed fselect shim is missing")


class TestStatic:
    @pytest.mark.static
    def test_metadata(self):
        meta = parse_xpkg(PKG_FILE)
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_no_typos(PKG_FILE)

    @pytest.mark.static
    def test_official_resource_matrix(self):
        lua = shutil.which("lua5.4") or shutil.which("lua")
        assert lua, "Lua is required to evaluate V2 resource declarations"
        source = r'''
function import() end
assert(loadfile(arg[1]))()
local expected = {
    linux = {x86_64="linux-musl.gz", aarch64="linux-musl.gz"},
    macosx = {aarch64="mac.gz"},
    windows = {x86_64="win.zip"},
}
local auto = package.extensions.autoupdate
assert(package.spec == "2")
assert(auto.source == "https://github.com/jhspetersson/fselect/releases")
assert(auto.resources.CN == nil)
for platform, arches in pairs(expected) do
    local p = assert(package.xpm[platform])
    local version = assert(p.latest.ref)
    local entry = assert(p[version])
    for arch, suffix in pairs(arches) do
        local hash = assert(entry.sha256[arch])
        assert(#hash == 64 and hash:match("^[a-f0-9]+$"))
        local wanted = "https://github.com/jhspetersson/fselect/releases/download/"
            .. version .. "/fselect-" .. arch .. "-" .. suffix
        local url = p.source:gsub("%${version}", version):gsub("%${arch}", arch)
        assert(url == wanted)
        assert(auto.resources.GLOBAL.url[platform][arch]:gsub("%${tag}", version) == wanted)
    end
    for arch in pairs(entry.sha256) do assert(arches[arch]) end
    for arch in pairs(auto.resources.GLOBAL.url[platform]) do assert(arches[arch]) end
end
'''
        result = subprocess.run([lua, "-", PKG_FILE], input=source, cwd=ROOT,
                                text=True, capture_output=True, timeout=30)
        assert result.returncode == 0, result.stdout + result.stderr


class TestIsolation:
    @pytest.mark.isolation
    def test_subos_compliance(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        source = (ROOT / PKG_FILE).read_text()
        imports = set(re.findall(r'import\("([^\"]+)"\)', source))
        assert imports == {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.xvm",
            "xim.pkgindex.payload", "xim.pkgindex.shell",
        }
        assert not re.search(r'\b(?:path\.|os\.(?:host|curdir|execv)\(|is_host\(|raise\()', source)


class TestIndex:
    @pytest.mark.index
    def test_register_and_search(self):
        run_xlings("config", "--add-xpkg", str(ROOT / PKG_FILE))
        assert PKG in run_xlings("search", under_test(PKG), "--agent")


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        run_xlings("install", under_test(PKG), "--yes", "--agent")
        assert Path(executable()).is_file()


class TestVerify:
    @pytest.mark.verify
    def test_version(self):
        result = subprocess.run([executable(), "--version"], capture_output=True,
                                text=True, timeout=30)
        assert result.returncode == 0, result.stderr
        match = re.fullmatch(r"fselect (\d+\.\d+\.\d+)", result.stdout.splitlines()[0])
        assert match, result.stdout
        if os.environ.get("XLINGS_TEST_VERSION"):
            assert match[1] == os.environ["XLINGS_TEST_VERSION"]

    @pytest.mark.verify
    def test_filesystem_query(self, tmp_path):
        (tmp_path / "selected.txt").write_text("hello")
        (tmp_path / "ignored.log").write_text("not selected")
        result = subprocess.run(
            [executable(), "name, size from . where name = 'selected.txt' into json"],
            cwd=tmp_path, capture_output=True, text=True, timeout=30,
        )
        assert result.returncode == 0, result.stderr
        rows = json.loads(result.stdout)
        assert len(rows) == 1, rows
        assert rows[0]["name"] == "selected.txt"
        assert int(rows[0]["size"]) == 5
