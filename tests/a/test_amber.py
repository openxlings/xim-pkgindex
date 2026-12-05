"""Amber metadata, isolated lifecycle, and offline source-to-Bash behavior."""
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
    assert_xim_add_succeeds,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xlings_client import XlingsClient
from tests.lib.xpkg_parser import parse_xpkg

PKG_FILE = "pkgs/a/amber.lua"
VERSION = "0.6.0-alpha"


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
    assert meta.name == "amber"
    assert meta.programs == ["amber"]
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
        "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.system",
        "xim.libxpkg.xvm", "xim.pkgindex.payload", "xim.pkgindex.winpath",
    }
    assert not re.search(r"\b(?:path\.|is_host\(|os\.host\(|raise\()", meta.raw_content)

@pytest.mark.index
def test_index_registration():
    assert_xim_add_succeeds(PKG_FILE)


@pytest.fixture(scope="module")
def installed_cli():
    package = under_test("amber", VERSION)
    ok, out = XlingsClient.install(package)
    assert ok, out
    exe = "amber.exe" if os.name == "nt" else "amber"
    root = Path(xlings_home())
    namespace = package.split(":", 1)[0]
    payload = root / "data" / "xpkgs" / f"{namespace}-x-amber" / VERSION / exe
    requested_subos = os.environ.get("XLINGS_TEST_SUBOS")
    names = [requested_subos] if requested_subos else ["current", "default"]
    shim = next((root / "subos" / name / "bin" / exe for name in names
                 if (root / "subos" / name / "bin" / exe).is_file()), None)
    try:
        assert payload.is_file(), f"Missing real release executable: {payload}"
        assert shim is not None, "Missing installed SubOS shim"
        yield shim
    finally:
        ok, out = XlingsClient.remove(package)
        assert ok, out
        assert not payload.exists(), f"Uninstall left payload: {payload}"
        if shim is not None:
            assert not shim.exists(), f"Uninstall left shim: {shim}"


def run_cli(cli, *args):
    return subprocess.run(
        [str(cli), *map(str, args)], capture_output=True, text=True,
        encoding="utf-8", timeout=30,
    )


@pytest.mark.lifecycle
def test_release_version(installed_cli):
    result = run_cli(installed_cli, "--version")
    assert result.returncode == 0, result.stderr
    assert result.stdout.strip() == f"amber {VERSION}"


@pytest.mark.verify
def test_compile_and_execute_offline(installed_cli, tmp_path):
    # Compile a quoted string without requiring network access, bc or a
    # postprocessor. Bash 3.2 is also the macOS system Bash target.
    source = tmp_path / "source with spaces.ab"
    output = tmp_path / "output with spaces.sh"
    source.write_text('let message = "Amber spaces & punctuation!"\necho(message)\n',
                      encoding="utf-8", newline="\n")
    result = run_cli(installed_cli, "build", "--target", "bash-3.2", "--no-proc", "*", source, output)
    assert result.returncode == 0, result.stdout + result.stderr
    script = output.read_text(encoding="utf-8")
    assert script.startswith("#!/usr/bin/env bash\n")
    bash = shutil.which("bash")
    if bash is None:
        pytest.skip("Bash is required to execute generated scripts; compiler output was verified")
    result = subprocess.run([bash, output.as_posix()], capture_output=True, text=True, timeout=30)
    assert result.returncode == 0, result.stderr
    assert result.stdout == "Amber spaces & punctuation!\n"


@pytest.mark.verify
def test_invalid_source_does_not_emit_script(installed_cli, tmp_path):
    source = tmp_path / "invalid.ab"
    output = tmp_path / "invalid.sh"
    source.write_text("let message =\n", encoding="utf-8", newline="\n")
    result = run_cli(installed_cli, "build", source, output)
    assert result.returncode != 0
    assert not output.exists()
