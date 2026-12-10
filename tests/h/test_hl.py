"""hl's isolated installation and structured-log filtering."""
import os
from pathlib import Path
import re
import subprocess

import pytest

from tests.lib.assertions import (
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

PKG = "hl"
PKG_FILE = "pkgs/h/hl.lua"


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_metadata(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_valid_xvm_node_kinds(meta)
        assert_no_typos(PKG_FILE)


class TestIsolation:
    @pytest.mark.isolation
    @pytest.mark.parametrize("assertion", [
        assert_no_exec_xvm,
        assert_no_bashrc_modification,
        assert_no_direct_path_modification,
        assert_uses_new_api,
        assert_no_direct_pkg_manager,
    ])
    def test_subos_compliance(self, assertion):
        assertion(PKG_FILE)

    @pytest.mark.isolation
    def test_portable_hook_api(self, meta):
        assert all(
            module.startswith("xim.libxpkg.") or module == "xim.pkgindex.payload"
            for module in meta.imports
        )
        assert not re.search(
            r"\b(?:path\.|os\.(?:host|arch|curdir|exists|execv)\(|raise\(|try\s*\{)",
            meta.raw_content,
        )


class TestIndex:
    @pytest.mark.index
    def test_xim_add(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test(PKG, os.environ.get("XLINGS_TEST_VERSION", "")))


def run_hl(*args, input=None, env=None):
    suffix = ".exe" if os.name == "nt" else ""
    subos = Path(xlings_home()) / "subos"
    name = os.environ.get("XLINGS_TEST_SUBOS", "current")
    bindir = subos / name / "bin"
    if name == "current" and not bindir.is_dir():
        bindir = subos / "default" / "bin"
    shim = bindir / ("hl" + suffix)
    assert shim.is_file(), f"Missing installed shim: {shim}"
    return subprocess.run(
        [str(shim), *args], input=input, env=env, capture_output=True,
        text=True, encoding="utf-8", timeout=15, check=True,
    ).stdout


class TestVerify:
    @pytest.mark.verify
    def test_version(self):
        version = run_hl("--version").strip()
        assert re.fullmatch(r"hl \d+\.\d+\.\d+(?:[-+].+)?", version), version
        if os.environ.get("XLINGS_TEST_VERSION"):
            assert version == "hl " + os.environ["XLINGS_TEST_VERSION"]

    @pytest.mark.verify
    def test_xvm_registered(self):
        assert_xvm_registered("hl")

    @pytest.mark.verify
    @pytest.mark.parametrize("input_format,records", [
        ("json", '{"level":"info","message":"keep this","status":200}\n'
                 '{"level":"error","message":"reject this","status":500}\n'),
        ("logfmt", 'level=info message="keep this" status=200\n'
                   'level=error message="reject this" status=500\n'),
    ])
    def test_filter_structured_logs(self, tmp_path, input_format, records):
        env = {key: value for key, value in os.environ.items()
               if not key.startswith("HL_")}
        env.update(HOME=str(tmp_path), XDG_CONFIG_HOME=str(tmp_path / "config"),
                   APPDATA=str(tmp_path / "config"))
        output = run_hl(
            "--paging", "never", "--color", "never", "--input-format", input_format,
            "--filter", "status=200", input=records, env=env,
        )
        assert "keep this" in output
        assert "status=200" in output
        assert "reject this" not in output
        assert "500" not in output
