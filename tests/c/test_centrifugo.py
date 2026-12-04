"""Centrifugo portable package and isolated configuration validation."""
import json
import os
from pathlib import Path
import re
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
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "centrifugo"
PKG_FILE = "pkgs/c/centrifugo.lua"
VERSION = "6.10.4"
ROOT = Path(__file__).resolve().parents[2]


@pytest.mark.static
def test_metadata():
    meta = parse_xpkg(PKG_FILE)
    for check in (assert_required_fields, assert_valid_spec, assert_valid_type,
                  assert_config_registers_package_name, assert_valid_xvm_node_kinds):
        check(meta)
    assert_no_typos(PKG_FILE)


@pytest.mark.isolation
@pytest.mark.parametrize("check", [
    assert_no_exec_xvm, assert_no_bashrc_modification,
    assert_no_direct_path_modification, assert_uses_new_api,
    assert_no_direct_pkg_manager,
])
def test_isolation(check):
    check(PKG_FILE)


@pytest.mark.isolation
def test_supported_hook_apis():
    source = (ROOT / PKG_FILE).read_text()
    imports = re.findall(r'import\("([^"]+)"\)', source)
    assert all(name.startswith("xim.libxpkg.") or name == "xim.pkgindex.payload"
               for name in imports)
    assert not re.search(r"\b(?:path\.|is_host\(|os\.(?:host|arch|exists|curdir|execv|files)\(|raise\()", source)


@pytest.mark.index
def test_register():
    assert_xim_add_succeeds(PKG_FILE)


@pytest.mark.lifecycle
def test_install():
    assert_install_succeeds(under_test(PKG, os.environ.get("XLINGS_TEST_VERSION", VERSION)))


def _shim():
    suffix = ".exe" if os.name == "nt" else ""
    subos = Path(xlings_home()) / "subos"
    for name in dict.fromkeys((os.environ.get("XLINGS_TEST_SUBOS", "current"), "default")):
        candidate = subos / name / "bin" / (PKG + suffix)
        if candidate.is_file():
            return str(candidate)
    pytest.fail(f"Missing Centrifugo shim under {subos}")


def _run(*args, cwd):
    return subprocess.run([_shim(), *args], cwd=cwd, capture_output=True,
                          text=True, timeout=15)


@pytest.mark.verify
def test_version(tmp_path):
    result = _run("version", cwd=tmp_path)
    assert result.returncode == 0, result.stdout + result.stderr
    assert os.environ.get("XLINGS_TEST_VERSION", VERSION) in result.stdout + result.stderr


@pytest.mark.verify
def test_generate_validate_and_reject_invalid_config(tmp_path):
    config = tmp_path / "config.json"
    generated = _run("genconfig", "--config", str(config), cwd=tmp_path)
    assert generated.returncode == 0, generated.stdout + generated.stderr
    document = json.loads(config.read_text())
    assert document["client"]["token"]["hmac_secret_key"], "Generated config lacks token signing secret"
    checked = _run("checkconfig", "--config", str(config), cwd=tmp_path)
    assert checked.returncode == 0, checked.stdout + checked.stderr
    config.write_text('{"client":')
    rejected = _run("checkconfig", "--config", str(config), cwd=tmp_path)
    assert rejected.returncode != 0, "Malformed configuration was accepted"
