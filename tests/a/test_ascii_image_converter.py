"""Official release registration and offline image-to-ASCII conversion."""
import os
from pathlib import Path
import re
import struct
import subprocess
import zlib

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
    assert_xim_add_succeeds,
)
from tests.lib.platform_utils import current_arch, current_platform, under_test, xlings_home
from tests.lib.xlings_client import XlingsClient
from tests.lib.xpkg_parser import parse_xpkg
from tests.lib.xvm_client import XvmClient

PKG = "ascii-image-converter"
PKG_FILE = "pkgs/a/ascii-image-converter.lua"
VERSION = "1.13.1"


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


@pytest.mark.static
def test_metadata(meta):
    assert_required_fields(meta)
    assert_valid_spec(meta)
    assert_valid_type(meta)
    assert_no_typos(PKG_FILE)
    assert meta.spec == "2"
    assert meta.name == PKG
    assert meta.programs == [PKG]
    assert {"linux", "macosx", "windows"} <= meta.platforms.keys()
    assert meta.has_installed and meta.has_install and meta.has_config and meta.has_uninstall
    assert_config_registers_package_name(meta)
    assert_valid_xvm_node_kinds(meta)


@pytest.mark.isolation
@pytest.mark.parametrize("check", [
    assert_no_exec_xvm,
    assert_no_bashrc_modification,
    assert_no_direct_path_modification,
    assert_no_direct_pkg_manager,
    assert_uses_new_api,
])
def test_isolation(check):
    check(PKG_FILE)


@pytest.mark.isolation
def test_runtime_api_boundary(meta):
    assert set(meta.imports) <= {
        "xim.libxpkg.pkginfo", "xim.libxpkg.xvm", "xim.pkgindex.payload",
    }
    assert not re.search(r"\b(?:path\.|is_host\(|os\.host\(|raise\()", meta.raw_content)


@pytest.mark.index
def test_index_registration():
    assert_xim_add_succeeds(PKG_FILE)


@pytest.fixture(scope="module")
def installed_cli():
    if current_platform() not in {"linux", "macosx", "windows"} or current_arch() not in {
        "x86_64", "amd64", "arm64", "aarch64",
    }:
        pytest.skip("Official recipe supports Linux/macOS/Windows x86_64 and aarch64")
    package = under_test(PKG, VERSION)
    ok, out = XlingsClient.install(package)
    assert ok, out
    subos = os.environ.get("XLINGS_TEST_SUBOS", "current")
    shim = Path(xlings_home()) / "subos" / subos / "bin" / PKG
    if os.name == "nt":
        shim = shim.with_suffix(".exe")
    try:
        assert shim.is_file(), f"Missing installed SubOS shim: {shim}"
        yield shim
    finally:
        ok, out = XlingsClient.remove(package)
        assert ok, out
        assert not shim.exists(), f"Uninstall left a shim: {shim}"
        assert not XvmClient.is_registered(PKG)


@pytest.mark.lifecycle
def test_release_registration(installed_cli):
    info = XvmClient.info(PKG)
    assert info is not None
    assert info["version"].split(":")[-1] == VERSION
    result = subprocess.run(
        [str(installed_cli), "--version"], capture_output=True,
        text=True, encoding="utf-8", timeout=15,
    )
    assert result.returncode == 0, result.stderr
    assert VERSION in result.stdout


@pytest.mark.verify
def test_offline_grayscale_image(installed_cli, tmp_path):
    # A valid 8x4 grayscale PNG: black left half, white right half. No image
    # library, GUI, downloaded fixture, color terminal or external font needed.
    def chunk(kind, data):
        return (struct.pack(">I", len(data)) + kind + data
                + struct.pack(">I", zlib.crc32(kind + data)))

    image = tmp_path / "black-white.png"
    image.write_bytes(
        b"\x89PNG\r\n\x1a\n"
        + chunk(b"IHDR", struct.pack(">IIBBBBB", 8, 4, 8, 0, 0, 0, 0))
        + chunk(b"IDAT", zlib.compress((b"\x00" + b"\x00" * 4 + b"\xff" * 4) * 4))
        + chunk(b"IEND", b"")
    )
    result = subprocess.run(
        [str(installed_cli), str(image), "--dimensions", "8,4", "--map", ".#"],
        capture_output=True, text=True, encoding="utf-8", timeout=15,
    )
    assert result.returncode == 0, result.stderr
    assert not result.stderr, result.stderr
    assert result.stdout.splitlines() == ["....####"] * 4
