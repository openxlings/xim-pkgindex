"""kail checks; offline CLI validation never needs or connects to a cluster."""
import os
from pathlib import Path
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
    assert_xvm_registered,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG_FILE = "pkgs/k/kail.lua"
VERSION = "0.17.4"


@pytest.mark.static
def test_metadata():
    meta = parse_xpkg(PKG_FILE)
    assert_required_fields(meta)
    assert_valid_spec(meta)
    assert_valid_type(meta)
    assert_config_registers_package_name(meta)
    assert_valid_xvm_node_kinds(meta)
    assert_no_typos(PKG_FILE)


@pytest.mark.isolation
def test_isolation():
    assert_no_exec_xvm(PKG_FILE)
    assert_no_bashrc_modification(PKG_FILE)
    assert_no_direct_path_modification(PKG_FILE)
    assert_no_direct_pkg_manager(PKG_FILE)
    assert_uses_new_api(PKG_FILE)


@pytest.mark.index
def test_register():
    assert_xim_add_succeeds(PKG_FILE)


@pytest.mark.lifecycle
def test_install():
    version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
    assert_install_succeeds(under_test("kail", version), timeout=300)


@pytest.fixture
def kail(tmp_path):
    subos = Path(xlings_home()) / "subos"
    selected = os.environ.get("XLINGS_TEST_SUBOS")
    roots = [subos / selected] if selected else [subos / "current", subos / "default"]
    names = ("kail.exe", "kail") if os.name == "nt" else ("kail",)
    shims = [root / "bin" / name for root in roots for name in names]
    shim = next((p for p in shims if p.is_file()), None)
    assert shim is not None, f"kail shim missing: {shims}"

    def run(*args):
        return subprocess.run(
            [str(shim), *args], capture_output=True, text=True, timeout=15,
            env={**os.environ, "KUBECONFIG": str(tmp_path / "no-kubeconfig"),
                 "KUBERNETES_MASTER": "", "KUBERNETES_SERVICE_HOST": ""},
        )

    return run


@pytest.mark.verify
def test_version(kail):
    result = kail("version")
    assert result.returncode == 0, result.stdout + result.stderr
    assert "v" + os.environ.get("XLINGS_TEST_VERSION", VERSION) in result.stdout
    assert_xvm_registered("kail")


@pytest.mark.verify
def test_help(kail):
    result = kail("--help")
    assert result.returncode == 0, result.stdout + result.stderr
    help_text = result.stdout + result.stderr
    assert "Tail for kubernetes pods" in help_text
    assert "--pod" in help_text and "--ns" in help_text


@pytest.mark.verify
@pytest.mark.parametrize("args,diagnostic", [
    (("--since", "invalid"), 'invalid duration "invalid"'),
    (("--xim-invalid-option",), "unknown long flag '--xim-invalid-option'"),
])
def test_rejects_invalid_arguments_before_cluster_access(kail, args, diagnostic):
    result = kail(*args)
    assert result.returncode == 1, result.stdout + result.stderr
    assert diagnostic in result.stderr
    assert "client config" not in result.stderr
