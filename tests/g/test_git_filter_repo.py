"""Official Python payload, dependency-bound xvm dispatch and real Git rewrites."""
import json
import os
from pathlib import Path
import re
import shutil
import subprocess

import pytest

from tests.lib.assertions import (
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
)
from tests.lib.platform_utils import current_platform, under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "git-filter-repo"
VERSION = "2.47.0"
PKG_FILE = "pkgs/g/git-filter-repo.lua"
ROOT = Path(__file__).resolve().parents[2]


def _run(args, **kwargs):
    result = subprocess.run(
        [str(arg) for arg in args], capture_output=True, text=True,
        timeout=240, **kwargs,
    )
    assert result.returncode == 0, result.stdout + result.stderr
    return result.stdout


def _xlings(*args):
    executable = Path(xlings_home()) / "bin" / "xlings"
    if not executable.is_file():
        found = shutil.which("xlings")
        assert found, "xlings is required for lifecycle tests"
        executable = Path(found)
    return _run([executable, *args, "--agent"], cwd=ROOT)


def _subos():
    base = Path(xlings_home()) / "subos"
    explicit = os.environ.get("XLINGS_TEST_SUBOS")
    for name in ([explicit] if explicit else ["current", "default"]):
        directory = base / name
        if (directory / ".xlings.json").is_file():
            return directory
    raise AssertionError("no initialized test SubOS")


@pytest.mark.static
@pytest.mark.parametrize("check", [
    assert_required_fields, assert_valid_spec, assert_valid_type,
    assert_valid_xvm_node_kinds,
])
def test_metadata(check):
    check(parse_xpkg(PKG_FILE))


@pytest.mark.isolation
@pytest.mark.parametrize("check", [
    assert_no_exec_xvm, assert_no_bashrc_modification,
    assert_no_direct_path_modification, assert_uses_new_api,
    assert_no_direct_pkg_manager, assert_no_typos,
])
def test_isolation(check):
    check(PKG_FILE)


def _lua(body, *args):
    lua = shutil.which("lua")
    if not lua:
        pytest.skip("Lua is required to exercise recipe failure cases")
    return _run([lua, "-", ROOT, *args], input=body, cwd=ROOT)


@pytest.mark.static
def test_resources_and_dependencies():
    _lua('''
        function import() end
        dofile(arg[1] .. "/pkgs/g/git-filter-repo.lua")
        assert(package.spec == "2")
        assert(#package.archs == 2)
        assert(package.xpm.linux and not package.xpm.macosx and not package.xpm.windows)
        local deps = table.concat(package.xpm.linux.deps.runtime, " ")
        assert(deps:find("xim:git@>=2.22", 1, true))
        assert(deps:find("xim:python@>=3.6", 1, true))
        local version = package.xpm.linux.latest.ref
        local resource = package.xpm.linux[version]
        for _, arch in ipairs(package.archs) do
            assert(#resource.sha256[arch] == 64)
        end
        assert(resource.sha256.x86_64 == resource.sha256.aarch64)
    ''')


@pytest.mark.static
def test_missing_payload_is_not_installed_and_cannot_configure(tmp_path):
    python = tmp_path / "python" / "bin"
    python.mkdir(parents=True)
    (python / "python3").touch()
    _lua('''
        function import() end
        function os.isfile(path)
            local f = io.open(path, "rb")
            if f then f:close(); return true end
            return false
        end
        pkginfo = {
            install_dir = function() return arg[2] .. "/missing" end,
            dep_install_dir = function() return arg[2] .. "/python" end,
            name = function() return "git-filter-repo" end,
        }
        payload = dofile(arg[1] .. "/libs/payload.lua")
        xvm = { add = function() error("must not register incomplete payload") end }
        dofile(arg[1] .. "/pkgs/g/git-filter-repo.lua")
        assert(not installed())
        local ok, err = pcall(config)
        assert(not ok and tostring(err):find("files missing", 1, true), tostring(err))
        assert(tostring(err):find("git-filter-repo", 1, true))
    ''', tmp_path)


@pytest.mark.static
@pytest.mark.parametrize("dependency", ["absent", "empty"])
def test_missing_python_fails_before_registration(tmp_path, dependency):
    (tmp_path / "empty").mkdir()
    _lua('''
        function import() end
        function os.isfile(path)
            local f = io.open(path, "rb")
            if f then f:close(); return true end
            return false
        end
        pkginfo = { dep_install_dir = function()
            if arg[3] == "absent" then return nil end
            return arg[2] .. "/empty"
        end }
        xvm = { add = function() error("must not register absent interpreter") end }
        dofile(arg[1] .. "/pkgs/g/git-filter-repo.lua")
        local ok, err = pcall(config)
        assert(not ok and tostring(err):find("no bin/python3", 1, true), tostring(err))
    ''', tmp_path, dependency)


@pytest.mark.index
def test_registration():
    _xlings("config", "--add-xpkg", ROOT / PKG_FILE)


@pytest.fixture(scope="module")
def installed():
    if current_platform() != "linux":
        pytest.skip("an indexed Git dependency is required; Linux only")
    _xlings("install", under_test(PKG, VERSION), "--yes")
    namespace = under_test(PKG).split(":", 1)[0]
    payload = Path(xlings_home()) / "data" / "xpkgs" / f"{namespace}-x-{PKG}" / VERSION
    assert (payload / PKG).is_file(), "installation must produce the actual script"
    subos = _subos()
    yield payload, subos
    _xlings("remove", under_test(PKG, VERSION), "--yes")
    assert not (subos / "bin" / PKG).exists()
    state = json.loads((subos / ".xlings.json").read_text())
    assert PKG not in state.get("workspace", {})
    assert not (payload / PKG).exists()


@pytest.mark.lifecycle
def test_payload_and_dependency_shims(installed):
    payload, subos = installed
    for name in (PKG, "COPYING", "COPYING.mit", "COPYING.gpl",
                 "Documentation/man1/git-filter-repo.1"):
        assert (payload / name).is_file(), name
    assert (payload / PKG).read_bytes().startswith(b"#!/usr/bin/env python3")
    state = json.loads((subos / ".xlings.json").read_text())
    for program in (PKG, "git", "python3"):
        assert program in state.get("workspace", {}), state
        assert (subos / "bin" / program).is_file()
    env = {**os.environ, "PATH": str(subos / "bin")}
    direct = _run([subos / "bin" / PKG, "--version"], cwd=payload.parent, env=env).strip()
    via_git = _run([subos / "bin" / "git", "filter-repo", "--version"], cwd=payload.parent, env=env).strip()
    assert re.fullmatch(r"[0-9a-f]{12}", direct), direct
    assert via_git == direct


def _repository(installed, tmp_path):
    _, subos = installed
    repo = tmp_path / "private history with spaces"
    repo.mkdir()
    env = {**os.environ, "PATH": str(subos / "bin"),
           "GIT_CONFIG_NOSYSTEM": "1", "GIT_CONFIG_GLOBAL": os.devnull,
           "GIT_AUTHOR_NAME": "Package Test", "GIT_AUTHOR_EMAIL": "test@example.invalid",
           "GIT_COMMITTER_NAME": "Package Test", "GIT_COMMITTER_EMAIL": "test@example.invalid"}
    git = subos / "bin" / "git"

    def run(*args):
        return _run([git, *args], cwd=repo, env=env)

    run("init", "-b", "main")
    (repo / "remove me.txt").write_text("private historical content\n")
    (repo / "keep.txt").write_text("keep this history\n")
    run("add", ".")
    run("-c", "commit.gpgsign=false", "commit", "-m", "initial history")
    (repo / "keep.txt").write_text("keep the second revision\n")
    run("-c", "commit.gpgsign=false", "commit", "-am", "retained change")
    return repo, run, git, env


@pytest.mark.verify
def test_git_subcommand_rewrites_history_without_host_tools(installed, tmp_path):
    repo, git, _, _ = _repository(installed, tmp_path)
    before = git("rev-parse", "HEAD")
    assert "remove me.txt" in git("rev-list", "--all", "--objects")
    git("filter-repo", "--force", "--path", "remove me.txt", "--invert-paths")
    assert git("rev-parse", "HEAD") != before
    assert "remove me.txt" not in git("rev-list", "--all", "--objects")
    assert "remove me.txt" not in git("log", "--all", "--format=", "--name-only")
    assert not (repo / "remove me.txt").exists()
    assert (repo / "keep.txt").read_text() == "keep the second revision\n"
    assert git("rev-list", "--count", "HEAD").strip() == "2"
    assert (repo / ".git" / "filter-repo" / "commit-map").is_file()


@pytest.mark.verify
def test_dirty_repository_is_not_rewritten_without_force(installed, tmp_path):
    repo, git, executable, env = _repository(installed, tmp_path)
    before = git("rev-parse", "HEAD")
    (repo / "keep.txt").write_text("uncommitted work\n")
    result = subprocess.run(
        [executable, "filter-repo", "--path", "remove me.txt", "--invert-paths"],
        cwd=repo, env=env, text=True, capture_output=True, timeout=60,
    )
    assert result.returncode != 0
    assert "Aborting:" in result.stdout + result.stderr
    assert git("rev-parse", "HEAD") == before
    assert (repo / "keep.txt").read_text() == "uncommitted work\n"
    assert "remove me.txt" in git("rev-list", "--all", "--objects")
