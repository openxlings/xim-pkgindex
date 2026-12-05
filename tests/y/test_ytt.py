"""ytt package contracts and offline YAML/data-values rendering through its shim."""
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

PKG_FILE = "pkgs/y/ytt.lua"


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_metadata(self, meta):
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
        assert_install_succeeds(under_test("ytt"))


@pytest.fixture
def ytt():
    subos = Path(xlings_home()) / "subos"
    selected = os.environ.get("XLINGS_TEST_SUBOS")
    candidates = [selected] if selected else ["current", "default"]
    suffix = ".exe" if os.name == "nt" else ""
    for name in candidates:
        binary = subos / name / "bin" / ("ytt" + suffix)
        if binary.is_file():
            return str(binary)
    pytest.fail("ytt shim missing from the test SubOS")


@pytest.fixture
def templates(tmp_path):
    schema = tmp_path / "schema.yml"
    schema.write_text(
        "#@data/values-schema\n---\nname: development\nreplicas: 1\n",
        encoding="utf-8",
    )
    template = tmp_path / "config.yml"
    template.write_text(
        '#@ load("@ytt:data", "data")\n---\n'
        "kind: Deployment\nmetadata:\n  name: #@ data.values.name\n"
        "spec:\n  replicas: #@ data.values.replicas\n",
        encoding="utf-8",
    )
    return ["-f", str(schema), "-f", str(template)]


class TestVerify:
    @pytest.mark.verify
    def test_version(self, ytt):
        result = subprocess.run(
            [ytt, "--version"], capture_output=True, text=True, timeout=15,
        )
        assert result.returncode == 0, result.stderr
        assert "ytt version " + os.environ.get("XLINGS_TEST_VERSION", "0.56.0") in result.stdout

    @pytest.mark.verify
    def test_render_data_values(self, ytt, templates):
        result = subprocess.run(
            [ytt, *templates, "--data-value", "name=production",
             "--data-value-yaml", "replicas=3", "--output", "json"],
            capture_output=True, text=True, timeout=15,
        )
        assert result.returncode == 0, result.stderr
        assert json.loads(result.stdout) == {
            "kind": "Deployment", "metadata": {"name": "production"},
            "spec": {"replicas": 3},
        }

    @pytest.mark.verify
    def test_reject_invalid_data_value(self, ytt, templates):
        result = subprocess.run(
            [ytt, *templates, "--data-value", "replicas=not-an-integer"],
            capture_output=True, text=True, timeout=15,
        )
        assert result.returncode != 0
        assert result.stdout == ""
        assert "replicas" in result.stderr
        assert "expected: integer" in result.stderr.lower()
