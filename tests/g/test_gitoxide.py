"""Gitoxide's official max-pure distribution and offline CLI behavior."""
import hashlib
import os
from pathlib import Path
import re
import shutil
import subprocess
import zlib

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

PKG = "gitoxide"
PKG_FILE = "pkgs/g/gitoxide.lua"
VERSION = "0.62.0"
ROOT = Path(__file__).resolve().parents[2]


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    @pytest.mark.parametrize("check", [
        assert_required_fields, assert_valid_spec, assert_valid_type,
        assert_valid_xvm_node_kinds, assert_config_registers_package_name,
    ])
    def test_metadata(self, meta, check):
        check(meta)

    @pytest.mark.static
    def test_no_typos(self):
        assert_no_typos(PKG_FILE)

    @pytest.mark.static
    def test_resource_matrix(self):
        lua = shutil.which("lua5.4") or shutil.which("lua")
        if not lua:
            pytest.skip("Lua interpreter is unavailable")
        subprocess.run([lua, "-", PKG_FILE], cwd=ROOT, input='''
import = function() end
dofile(arg[1])
assert(package.spec == "2")
assert(#package.archs == 2)
assert(#package.programs == 2)
assert(package.programs[1] == "gix" and package.programs[2] == "ein")
local targets = { linux = "unknown-linux-musl.tar.gz", macosx = "apple-darwin.tar.gz", windows = "pc-windows-msvc.zip" }
for platform, target in pairs(targets) do
    local p = assert(package.xpm[platform])
    local version = assert(p.latest.ref)
    assert(version == "0.62.0")
    local entry = assert(p[version])
    local count = 0
    for arch, hash in pairs(entry.sha256) do
        assert(arch == "x86_64" or arch == "aarch64")
        assert(#hash == 64 and hash:match("^%x+$"))
        local url = p.source:gsub("%${version}", version):gsub("%${arch}", arch)
        assert(url == "https://github.com/GitoxideLabs/gitoxide/releases/download/v" .. version .. "/gitoxide-max-pure-v" .. version .. "-" .. arch .. "-" .. target)
        count = count + 1
    end
    assert(count == 2)
end
''', text=True, capture_output=True, check=True)


class TestIsolation:
    @pytest.mark.isolation
    @pytest.mark.parametrize("check", [
        assert_no_exec_xvm, assert_no_bashrc_modification,
        assert_no_direct_path_modification, assert_no_direct_pkg_manager,
        assert_uses_new_api,
    ])
    def test_isolation(self, check):
        check(PKG_FILE)

    @pytest.mark.isolation
    def test_portable_recipe_api(self, meta):
        assert all(name.startswith(("xim.libxpkg.", "xim.pkgindex.")) for name in meta.imports)
        assert not re.search(r"\b(?:path\.|is_host\(|os\.host\(|raise\()", meta.raw_content)


class TestIndex:
    @pytest.mark.index
    def test_register(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test(PKG, VERSION))


def _shim(program):
    home = Path(xlings_home())
    subos = os.environ.get("XLINGS_TEST_SUBOS", "current")
    bindir = home / "subos" / subos / "bin"
    if not bindir.is_dir() and subos == "current":
        bindir = home / "subos" / "default" / "bin"
    suffix = ".exe" if os.name == "nt" else ""
    shim = bindir / (program + suffix)
    assert shim.is_file(), f"Missing installed shim: {shim}"
    return shim


def _run(program, *args):
    result = subprocess.run([str(_shim(program)), *map(str, args)],
                            capture_output=True, text=True, encoding="utf-8", timeout=30)
    assert result.returncode == 0, result.stdout + result.stderr
    return result.stdout


class TestVerify:
    @pytest.mark.verify
    @pytest.mark.parametrize("program", ["gix", "ein"])
    def test_versions(self, program):
        assert VERSION in _run(program, "--version")

    @pytest.mark.verify
    def test_group_has_no_phantom_executable(self):
        suffix = ".exe" if os.name == "nt" else ""
        assert not _shim("gix").with_name("gitoxide" + suffix).exists()

    @pytest.mark.verify
    def test_offline_repository(self, tmp_path):
        repo = tmp_path / "repository"
        _run("ein", "init", repo)
        gitdir = repo / ".git"
        assert (gitdir / "HEAD").is_file()
        assert (gitdir / "config").is_file()

        # Write a real loose object without requiring a separate host Git install.
        content = b"gitoxide offline payload verification\n"
        object_bytes = b"blob " + str(len(content)).encode() + b"\0" + content
        oid = hashlib.sha1(object_bytes).hexdigest()
        object_file = gitdir / "objects" / oid[:2] / oid[2:]
        object_file.parent.mkdir(parents=True, exist_ok=True)
        object_file.write_bytes(zlib.compress(object_bytes))
        assert _run("gix", "--repository", repo, "cat", oid) == content.decode()
        assert oid in _run("gix", "--repository", repo, "revision", "resolve", oid)

        (repo / "untracked.txt").write_text("new file\n", encoding="utf-8")
        status = _run("gix", "--repository", repo, "status", "--format", "simplified")
        assert "? untracked.txt" in status
