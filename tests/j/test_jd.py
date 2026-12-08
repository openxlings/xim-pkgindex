"""jd package contracts and structural JSON diff/patch through the installed shim."""
import json
import os
from pathlib import Path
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
    assert_xim_add_succeeds,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG_FILE = "pkgs/j/jd.lua"


class TestStatic:
    @pytest.mark.static
    def test_metadata(self):
        meta = parse_xpkg(PKG_FILE)
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_no_typos(PKG_FILE)


class TestIsolation:
    @pytest.mark.isolation
    @pytest.mark.parametrize("check", [
        assert_no_bashrc_modification,
        assert_no_direct_path_modification,
        assert_no_direct_pkg_manager,
        assert_no_exec_xvm,
        assert_uses_new_api,
    ])
    def test_isolation(self, check):
        check(PKG_FILE)


class TestIndex:
    @pytest.mark.index
    def test_register(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test("jd", os.environ.get("XLINGS_TEST_VERSION", "2.5.0")))


@pytest.fixture
def jd():
    subos = Path(xlings_home()) / "subos"
    selected = os.environ.get("XLINGS_TEST_SUBOS")
    candidates = [selected] if selected else ["current", "default"]
    suffix = ".exe" if os.name == "nt" else ""
    for name in candidates:
        binary = subos / name / "bin" / ("jd" + suffix)
        if binary.is_file():
            return str(binary)
    pytest.fail("jd shim missing from the test SubOS")


def run(jd, *args):
    return subprocess.run([jd, *map(str, args)], capture_output=True, text=True, timeout=15)


class TestVerify:
    @pytest.mark.verify
    def test_version_and_help(self, jd):
        version = run(jd, "-version")
        assert version.returncode == 0, version.stderr
        assert os.environ.get("XLINGS_TEST_VERSION", "2.5.0") in version.stdout
        help_output = run(jd, "-h")
        assert help_output.returncode == 0, help_output.stderr
        assert "Patch mode" in help_output.stdout + help_output.stderr

    @pytest.mark.verify
    @pytest.mark.parametrize("diff_format", ["jd", "patch", "merge"])
    def test_diff_patch_round_trip(self, jd, tmp_path, diff_format):
        before = {"name": "before", "items": [1, 2, 3], "obsolete": True}
        after = {"name": "after", "items": [1, 4, 3, 5], "added": {"enabled": True}}
        source = tmp_path / "before.json"
        target = tmp_path / "after.json"
        patch = tmp_path / "change.patch"
        source.write_text(json.dumps(before), encoding="utf-8")
        target.write_text(json.dumps(after), encoding="utf-8")
        diff = run(jd, "-f", diff_format, source, target)
        assert diff.returncode == 1, diff.stderr
        patch.write_text(diff.stdout, encoding="utf-8")
        patched = run(jd, "-p", "-f", diff_format, patch, source)
        assert patched.returncode == 0, patched.stderr
        assert json.loads(patched.stdout) == after
        unchanged = run(jd, source, source)
        assert unchanged.returncode == 0, unchanged.stderr
        assert unchanged.stdout == ""
