"""Tests for arm-mingw-gcc (Arm's GNU toolchain for Windows on Arm64, repacked at xlings-res)."""
import json
import os
import re
import subprocess
from pathlib import Path

import pytest

from tests.lib.assertions import (
    assert_install_succeeds,
    assert_no_bashrc_modification,
    assert_no_direct_path_modification,
    assert_no_exec_xvm,
    assert_no_typos,
    assert_required_fields,
    assert_uses_new_api,
    assert_valid_spec,
    assert_valid_type,
    assert_xim_add_succeeds,
    assert_xvm_shim_exists,
)
from tests.lib.platform_utils import current_arch, current_platform, subos_bin_dir
from tests.lib.xpkg_parser import parse_xpkg

NAME = "arm-mingw-gcc"
VERSION = "17.0.0-2026.12.19"
PKG = f"xim:{NAME}@{VERSION}"
PKG_FILE = "pkgs/a/arm-mingw-gcc.lua"
ASSET = f"{NAME}-{VERSION}-windows-aarch64.zip"
ADMISSION = Path(".agents/docs/2026-12-20-arm-mingw-gcc-windows-aarch64-resource-admission.json")

on_windows_arm64 = pytest.mark.skipif(
    not (current_platform() == "windows" and current_arch() in ("aarch64", "arm64")),
    reason="the toolchain runs on Windows on ARM64")


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_required_fields(self, meta):
        assert_required_fields(meta)

    @pytest.mark.static
    def test_valid_spec(self, meta):
        assert_valid_spec(meta)

    @pytest.mark.static
    def test_valid_type(self, meta):
        assert_valid_type(meta)

    @pytest.mark.static
    def test_no_typos(self):
        assert_no_typos(PKG_FILE)

    @pytest.mark.static
    def test_it_registers_the_gcc_group_and_the_prefixed_drivers(self, meta):
        """The GCC of Windows on ARM64 registers the group xim:gcc registers, with no flavor, and
        the target-prefixed drivers (docs/10, "Programs, versions and flavors")."""
        for prog in ("gcc", "g++", "c++", "cpp", "gcc-ar", "gcov", "aarch64-w64-mingw32-g++"):
            assert prog in meta.programs, prog
        assert "flavor =" not in meta.raw_content

    @pytest.mark.static
    def test_the_version_is_ordered(self):
        """A prerelease named by Arm's release: eight digits after a dash read as a commit, which
        has no release order for the updater."""
        assert re.fullmatch(r"17\.0\.0-\d{4}\.\d{2}\.\d{2}", VERSION)

    @pytest.mark.static
    def test_windows_on_arm64_alone(self, meta):
        """The release's cross toolchains need the host's libraries, and are no payload here."""
        source = meta.raw_content
        assert re.search(r'archs = \{"aarch64"\}', source)
        assert "linux = {" not in source and "macosx = {" not in source

    @pytest.mark.static
    def test_the_asset_is_the_admitted_one(self, meta):
        """The digest is the admission record's, both regions read back (docs/11, gate 2)."""
        record = json.loads(ADMISSION.read_text(encoding="utf-8"))
        assert record["status"] == "passed"
        sha256 = record["archives"][ASSET]
        source = meta.raw_content
        assert source.count(f'sha256 = "{sha256}"') == 1
        for host in ("https://github.com/xlings-res/", "https://gitcode.com/xlings-res-1/"):
            assert f"{host}{NAME}/releases/download/{VERSION}/{ASSET}" in source, host
        assert f'["latest"] = {{ ref = "{VERSION}" }}' in source

    @pytest.mark.static
    def test_autoupdate_names_windows_aarch64(self, meta):
        source = meta.raw_content
        assert len(re.findall(r"windows = \{\s*aarch64 = ", source)) == 2, "GLOBAL and CN"


class TestIndex:
    @pytest.mark.index
    def test_xim_add(self):
        assert_xim_add_succeeds(PKG_FILE)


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


class TestLifecycle:
    @pytest.mark.lifecycle
    @on_windows_arm64
    def test_install(self):
        assert_install_succeeds(PKG, timeout=1200)


class TestVerify:
    @pytest.mark.verify
    @on_windows_arm64
    def test_shims(self):
        for prog in ("gcc", "g++", "aarch64-w64-mingw32-gcc", "aarch64-w64-mingw32-g++"):
            assert_xvm_shim_exists(prog)

    @pytest.mark.verify
    @on_windows_arm64
    def test_import_std_and_an_exception(self, tmp_path):
        """import std and a caught exception, linked -static, run (SJLJ exceptions)."""
        gxx = os.path.join(subos_bin_dir(), "aarch64-w64-mingw32-g++")
        manifest = subprocess.run([gxx, "-print-file-name=libstdc++.modules.json"],
                                  capture_output=True, text=True, timeout=60).stdout.strip()
        std = Path(manifest).parent / "include" / "c++" / "bits" / "std.cc"
        assert std.is_file(), manifest
        main = tmp_path / "main.cpp"
        main.write_text('import std;\nint main() { try { throw std::runtime_error("e"); }\n'
                        '  catch (const std::exception& e) { std::println("caught {}", e.what()); } }\n')
        exe = tmp_path / "main.exe"
        r = subprocess.run([gxx, "-std=c++26", "-fmodules", str(std), str(main), "-static",
                            "-lstdc++exp", "-o", str(exe)], capture_output=True, text=True,
                           timeout=600, cwd=tmp_path)
        assert r.returncode == 0, r.stderr
        out = subprocess.run([str(exe)], capture_output=True, text=True, timeout=60)
        assert out.stdout.strip() == "caught e", out.stdout + out.stderr
