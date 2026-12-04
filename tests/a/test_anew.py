"""anew release metadata and stdin-to-file deduplication behavior."""
import os
from pathlib import Path
import re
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
    assert_xim_add_succeeds,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xlings_client import XlingsClient
from tests.lib.xpkg_parser import parse_xpkg
from tests.lib.xvm_client import XvmClient

PKG = "anew"
PKG_FILE = "pkgs/a/anew.lua"
VERSION = "0.1.1"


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
    assert set(meta.platforms) == {"linux", "macosx", "windows"}
    assert meta.has_installed and meta.has_install and meta.has_config and meta.has_uninstall
    assert meta.has_xvm_enable
    assert_config_registers_package_name(meta)
    assert_valid_xvm_node_kinds(meta)


@pytest.mark.static
def test_release_matrix(meta):
    source = Path(meta.filepath).read_text(encoding="utf-8")
    assert source.count('ref = "0.1.1"') == 3
    assert len(re.findall(r'sha256 = "[0-9a-f]{64}"', source)) == 3
    assert "aarch64" not in source
    assert "anew-linux-amd64-0.1.1.tgz" in source
    assert "anew-darwin-amd64-0.1.1.tgz" in source
    assert "anew-windows-amd64-0.1.1.zip" in source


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
        "xim.libxpkg.fs",
        "xim.libxpkg.pkginfo",
        "xim.libxpkg.system",
        "xim.libxpkg.xvm",
        "xim.pkgindex.payload",
    }
    assert not re.search(r"\b(?:path\.|is_host\(|os\.host\(|raise\()", meta.raw_content)


@pytest.mark.index
def test_index_registration():
    assert_xim_add_succeeds(PKG_FILE)


def _installed_shim() -> Path:
    binary = "anew.exe" if os.name == "nt" else "anew"
    subos = os.environ.get("XLINGS_TEST_SUBOS", "current")
    root = Path(xlings_home()) / "subos"
    candidates = [subos]
    if subos == "current":
        candidates.append("default")
    for name in candidates:
        shim = root / name / "bin" / binary
        if shim.is_file():
            return shim
    pytest.fail(f"Missing {binary} shim in XLINGS_TEST_SUBOS={subos!r} under {root}")


@pytest.fixture(scope="module")
def installed_cli():
    package = under_test(PKG, VERSION)
    ok, output = XlingsClient.install(package, timeout=180)
    assert ok, output
    shim = _installed_shim()
    try:
        info = XvmClient.info(PKG)
        assert info is not None, f"{PKG} was not registered in xvm"
        assert info["version"].split(":")[-1] == VERSION
        yield shim
    finally:
        ok, output = XlingsClient.remove(package)
        assert ok, output
        assert not shim.exists(), f"Uninstall left the {PKG} shim: {shim}"
        assert not XvmClient.is_registered(PKG), f"Uninstall left {PKG} registered"


@pytest.mark.lifecycle
def test_release_registration(installed_cli):
    assert installed_cli.is_file()


@pytest.mark.verify
def test_stdin_skips_duplicates_and_appends_new_lines(installed_cli, tmp_path):
    destination = tmp_path / "existing.txt"
    destination.write_bytes(b"kept\n")
    result = subprocess.run(
        [str(installed_cli), str(destination)],
        input="kept\nfirst\nfirst\nsecond\n",
        capture_output=True,
        text=True,
        encoding="utf-8",
        cwd=tmp_path,
        timeout=15,
    )
    assert result.returncode == 0, result.stderr
    assert result.stdout == "first\nsecond\n"
    assert result.stderr == ""
    assert destination.read_bytes() == b"kept\nfirst\nsecond\n"

    repeated = subprocess.run(
        [str(installed_cli), str(destination)],
        input="second\nthird\n",
        capture_output=True,
        text=True,
        encoding="utf-8",
        cwd=tmp_path,
        timeout=15,
    )
    assert repeated.returncode == 0, repeated.stderr
    assert repeated.stdout == "third\n"
    assert repeated.stderr == ""
    assert destination.read_bytes() == b"kept\nfirst\nsecond\nthird\n"
