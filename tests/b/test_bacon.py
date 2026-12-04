"""bacon recipe metadata, isolation, registration and native CLI checks."""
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
    assert_required_fields,
    assert_uses_new_api,
    assert_valid_spec,
    assert_valid_type,
    assert_xim_add_succeeds,
)
from tests.lib.platform_utils import skip_if_not, under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

RECIPE = Path(__file__).resolve().parents[2] / "pkgs/b/bacon.lua"


@pytest.mark.static
def test_metadata():
    meta = parse_xpkg(str(RECIPE))
    assert_required_fields(meta)
    assert_valid_spec(meta)
    assert_valid_type(meta)
    assert_config_registers_package_name(meta)


@pytest.mark.isolation
def test_isolation():
    for check in (
        assert_no_bashrc_modification,
        assert_no_direct_path_modification,
        assert_no_direct_pkg_manager,
        assert_no_exec_xvm,
        assert_uses_new_api,
    ):
        check(str(RECIPE))


@pytest.mark.index
def test_registration():
    assert_xim_add_succeeds(str(RECIPE))


@pytest.mark.lifecycle
@skip_if_not("linux")
def test_install():
    assert_install_succeeds(under_test("bacon"))


@pytest.mark.verify
@skip_if_not("linux")
def test_help_without_project_configuration(tmp_path):
    """The installed CLI works without a project and does not create config."""
    home = Path(xlings_home())
    candidates = [home / "subos" / name / "bin" / "bacon" for name in ("current", "default")]
    executable = next((str(path) for path in candidates if path.is_file()), None)
    assert executable, "bacon shim missing from isolated home"
    result = subprocess.run(
        [executable, "--help"], cwd=tmp_path, capture_output=True,
        text=True, timeout=15, check=True,
    )
    assert "--headless" in result.stdout
    assert "--init" in result.stdout
    assert not list(tmp_path.iterdir()), "help must not create project configuration"
