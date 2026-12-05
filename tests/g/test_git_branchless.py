"""Official git-branchless binaries and repository-local workflow setup."""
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
from tests.lib.xpkg_parser import parse_xpkg

PKG = "git-branchless"
VERSION = "0.11.1"
PKG_FILE = "pkgs/g/git-branchless.lua"
ROOT = Path(__file__).resolve().parents[2]
SUFFIX = ".exe" if os.name == "nt" else ""


def _run(args, **kwargs):
    result = subprocess.run(
        [str(arg) for arg in args], capture_output=True, text=True,
        timeout=120, **kwargs,
    )
    assert result.returncode == 0, result.stdout + result.stderr
    return result.stdout


def _xlings(*args):
    executable = shutil.which("xlings")
    assert executable, "native xlings is required"
    return _run([executable, *args, "--agent"], cwd=ROOT)


def _shim():
    base = Path(xlings_home()) / "subos"
    names = [os.environ["XLINGS_TEST_SUBOS"]] if os.environ.get("XLINGS_TEST_SUBOS") else ["current", "default"]
    for name in names:
        executable = base / name / "bin" / (PKG + SUFFIX)
        if executable.is_file():
            return executable
    raise AssertionError("git-branchless SubOS shim is missing")


@pytest.fixture(scope="module")
def installed():
    _xlings("install", under_test(PKG, VERSION), "-y")
    namespace = under_test(PKG).split(":", 1)[0]
    directory = Path(xlings_home()) / "data" / "xpkgs" / f"{namespace}-x-{PKG}" / VERSION
    executable = directory / (PKG + SUFFIX)
    assert executable.is_file()
    yield directory
    _xlings("remove", under_test(PKG), "-y")
    assert not executable.exists(), "uninstall left the package payload behind"
    for name in ("current", "default"):
        assert not os.path.lexists(Path(xlings_home()) / "subos" / name / "bin" / (PKG + SUFFIX))


@pytest.mark.static
@pytest.mark.parametrize("check", [
    assert_required_fields, assert_valid_spec, assert_valid_type,
    assert_config_registers_package_name, assert_valid_xvm_node_kinds,
])
def test_metadata(check):
    check(parse_xpkg(PKG_FILE))


@pytest.mark.isolation
@pytest.mark.parametrize("check", [
    assert_no_typos, assert_no_exec_xvm, assert_no_bashrc_modification,
    assert_no_direct_path_modification, assert_no_direct_pkg_manager,
    assert_uses_new_api,
])
def test_isolation(check):
    check(PKG_FILE)


@pytest.mark.isolation
def test_portable_hook_api():
    content = parse_xpkg(PKG_FILE).raw_content
    assert not re.search(r"\b(?:path\.|is_host\(|os\.host\(|raise\()", content)


@pytest.mark.index
def test_registration():
    assert_xim_add_succeeds(PKG_FILE)


@pytest.mark.lifecycle
def test_install_and_reinstall(installed):
    _xlings("install", under_test(PKG, VERSION), "-y")
    for filename in ("LICENSE-MIT", "LICENSE-APACHE", "README.md"):
        assert (installed / filename).is_file()
    if os.name == "nt":
        assert (installed / "vcruntime140.dll").is_file()
    assert VERSION in _run([_shim(), "--version"])


@pytest.mark.verify
def test_repository_init_query_and_uninstall(installed, tmp_path):
    git = shutil.which("git")
    assert git, "git-branchless requires Git"
    repo = tmp_path / "repository"
    env = os.environ.copy()
    env.update({
        "GIT_CONFIG_NOSYSTEM": "1",
        "GIT_CONFIG_GLOBAL": str(tmp_path / "global.gitconfig"),
        "GIT_AUTHOR_NAME": "Branchless Test", "GIT_AUTHOR_EMAIL": "test@example.invalid",
        "GIT_COMMITTER_NAME": "Branchless Test", "GIT_COMMITTER_EMAIL": "test@example.invalid",
        "GIT_TERMINAL_PROMPT": "0",
    })
    executable = _shim()
    env["PATH"] = str(executable.parent) + os.pathsep + env.get("PATH", "")
    _run([git, "init", "--initial-branch=main", repo], env=env)
    _run([git, "-C", repo, "-c", "commit.gpgsign=false", "commit", "--allow-empty", "-m", "base"], env=env)
    oid = _run([git, "-C", repo, "rev-parse", "HEAD"], env=env).strip()
    _run([executable, "init", "--main-branch", "main"], cwd=repo, env=env)
    assert (repo / ".git" / "branchless").is_dir()
    assert _run([executable, "query", "--raw", "main"], cwd=repo, env=env).strip() == oid
    _run([executable, "init", "--uninstall"], cwd=repo, env=env)
    assert not (tmp_path / "global.gitconfig").exists(), "workflow setup must remain repository-local"
