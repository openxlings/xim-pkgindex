"""Tinymist portable resources, isolation and offline Typst compilation."""
import os
from pathlib import Path
import re
import shutil
import subprocess

import pytest

from tests.lib.assertions import (
    assert_required_fields, assert_valid_spec, assert_valid_type,
    assert_no_typos, assert_valid_xvm_node_kinds,
    assert_no_exec_xvm, assert_no_bashrc_modification,
    assert_no_direct_path_modification, assert_uses_new_api,
    assert_no_direct_pkg_manager, assert_xim_add_succeeds,
    assert_install_succeeds,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "tinymist"
PKG_FILE = "pkgs/t/tinymist.lua"
VERSION = "0.15.14"


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


def _tinymist():
    """Use this test home's shim, never a pre-existing tool on the host PATH."""
    subos = Path(xlings_home()) / "subos"
    names = [os.environ["XLINGS_TEST_SUBOS"]] if os.environ.get("XLINGS_TEST_SUBOS") else ["current", "default"]
    executable = "tinymist.exe" if os.name == "nt" else "tinymist"
    for name in names:
        shim = subos / name / "bin" / executable
        if shim.is_file():
            return str(shim)
    pytest.fail(f"Tinymist shim is missing in test home {subos}")


def _compile(tmp_path, source):
    document = tmp_path / "document.typ"
    document.write_text(source, encoding="utf-8")
    output = tmp_path / "document.pdf"
    packages = tmp_path / "packages"
    packages.mkdir()
    cache = tmp_path / "package-cache"
    cache.mkdir()
    result = subprocess.run(
        [_tinymist(), "compile", "--ignore-system-fonts",
         "--package-path", str(packages), "--package-cache-path", str(cache),
         "--root", str(tmp_path), str(document), str(output)],
        cwd=tmp_path, capture_output=True, text=True, timeout=30,
    )
    return result, output


class TestStatic:
    @pytest.mark.static
    def test_required_fields(self, meta):
        assert_required_fields(meta)

    @pytest.mark.static
    def test_valid_spec_and_type(self, meta):
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert meta.spec == "2"

    @pytest.mark.static
    def test_no_typos(self):
        assert_no_typos(PKG_FILE)

    @pytest.mark.static
    def test_program_registration(self, meta):
        assert_valid_xvm_node_kinds(meta)
        assert meta.programs == [PKG]
        assert re.findall(r'xvm\.add\("([^"]+)"', meta.raw_content) == [PKG]

    @pytest.mark.static
    def test_portable_api_boundary(self, meta):
        code = "\n".join(line for line in meta.raw_content.splitlines()
                         if not line.lstrip().startswith("--"))
        for pattern in (r"\bpath\.", r"\bos\.host\s*\(", r"\bis_host\s*\(",
                        r"\btry\s*\{", r"\braise\s*\(", r"LD_LIBRARY_PATH\s*="):
            assert not re.search(pattern, code), pattern
        imports = re.findall(r'import\("([^"]+)"\)', code)
        assert all(name.startswith("xim.libxpkg.") or name == "xim.pkgindex.payload"
                   for name in imports)

    @pytest.mark.static
    def test_complete_resource_and_update_matrix(self):
        lua = shutil.which("lua5.4") or shutil.which("lua")
        if not lua:
            pytest.skip("Lua interpreter is unavailable")
        script = '''
import = function() end
dofile(arg[1])
local version = arg[2]
local auto = package.extensions.autoupdate
assert(auto.source == package.repo .. "/releases")
assert(auto.resources.CN == nil)
local targets = {linux = "unknown-linux-musl.tar.gz",
                 macosx = "apple-darwin.tar.gz", windows = "pc-windows-msvc.zip"}
assert(#package.archs == 2 and package.archs[1] == "x86_64" and package.archs[2] == "aarch64")
for platform, suffix in pairs(targets) do
    local section = assert(package.xpm[platform])
    assert(section.latest.ref == version)
    assert(section.deps == nil)
    for _, arch in ipairs(package.archs) do
        local item = assert(section[version][arch], "missing arch entry: " .. platform .. "/" .. arch)
        local hash = assert(item.sha256, "missing sha256: " .. platform .. "/" .. arch)
        assert(#hash == 64 and hash:match("^%x+$"))
        local url = assert(item.url, "missing url: " .. platform .. "/" .. arch)
        local expected = package.repo .. "/releases/download/v" .. version .. "/tinymist-" .. arch .. "-" .. suffix
        assert(url == expected, url)
        assert(auto.resources.GLOBAL.url[platform][arch]:gsub("%${tag}", "v" .. version) == expected)
    end
end
'''
        subprocess.run([lua, "-", PKG_FILE, VERSION], input=script, text=True,
                       capture_output=True, check=True, timeout=10)


class TestIsolation:
    @pytest.mark.isolation
    def test_no_exec_xvm(self):
        assert_no_exec_xvm(PKG_FILE)

    @pytest.mark.isolation
    def test_no_bashrc(self):
        assert_no_bashrc_modification(PKG_FILE)

    @pytest.mark.isolation
    def test_no_path_modification(self):
        assert_no_direct_path_modification(PKG_FILE)

    @pytest.mark.isolation
    def test_new_api(self):
        assert_uses_new_api(PKG_FILE)

    @pytest.mark.isolation
    def test_no_direct_pkg_manager(self):
        assert_no_direct_pkg_manager(PKG_FILE)


class TestIndex:
    @pytest.mark.index
    def test_xim_add(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test(PKG, VERSION))


class TestVerify:
    @pytest.mark.verify
    def test_version(self):
        result = subprocess.run([_tinymist(), "--version"], capture_output=True,
                                text=True, timeout=15, check=True)
        expected = re.escape(os.environ.get("XLINGS_TEST_VERSION", VERSION))
        assert re.search(rf"^Build Git Describe:\s+v{expected}\s*$", result.stdout, re.MULTILINE)

    @pytest.mark.verify
    def test_payload_executable(self):
        executable = "tinymist.exe" if os.name == "nt" else "tinymist"
        version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        payloads = list((Path(xlings_home()) / "data" / "xpkgs").glob(f"*-x-tinymist/{version}/{executable}"))
        assert len(payloads) == 1, f"Expected one installed Tinymist payload, got {payloads}"
        assert payloads[0].stat().st_size > 0
        assert os.access(payloads[0], os.X_OK)
        assert Path(_tinymist()).is_file()

    @pytest.mark.verify
    def test_offline_document_compiles(self, tmp_path):
        result, output = _compile(
            tmp_path,
            '#set page(width: 4cm, height: 4cm, margin: 0pt)\n'
            '#rect(width: 2cm, height: 2cm, fill: rgb("2468ac"))\n',
        )
        assert result.returncode == 0, result.stdout + result.stderr
        assert output.read_bytes().startswith(b"%PDF-"), "No PDF was produced"
        assert not list((tmp_path / "package-cache").iterdir())

    @pytest.mark.verify
    def test_invalid_document_is_rejected(self, tmp_path):
        result, output = _compile(tmp_path, "#let broken = (\n")
        assert result.returncode != 0
        assert "error" in (result.stdout + result.stderr).lower()
        assert not output.exists()
