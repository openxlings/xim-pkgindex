"""ghorg package contracts and credential-free local Git pull verification."""
import os
from pathlib import Path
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

PKG_FILE = "pkgs/g/ghorg.lua"
VERSION = os.environ.get("XLINGS_TEST_VERSION", "1.11.18")
ROOT = Path(__file__).resolve().parents[2]


@pytest.mark.static
def test_metadata():
    meta = parse_xpkg(PKG_FILE)
    for check in (assert_required_fields, assert_valid_spec, assert_valid_type,
                  assert_valid_xvm_node_kinds, assert_config_registers_package_name):
        check(meta)
    assert_no_typos(PKG_FILE)


@pytest.mark.static
def test_resource_and_runtime_dependency_matrix():
    lua = shutil.which("lua5.4") or shutil.which("lua")
    assert lua, "Lua is required to evaluate the resource table"
    subprocess.run([lua, "-", str(ROOT / PKG_FILE)], input=r'''
import = function() end
dofile(arg[1])
assert(package.spec == "2" and package.name == "ghorg")
assert(package.licenses[1] == "Apache-2.0")
local expected = {linux = {"x86_64", "aarch64"}, windows = {"x86_64"}}
local update = package.extensions.autoupdate
assert(update.source == package.repo .. "/releases")
for platform, arches in pairs(expected) do
    local section = assert(package.xpm[platform])
    assert(section.deps.runtime[1] == "xim:git")
    local resource = assert(section[section.latest.ref])
    local templates = assert(update.resources.GLOBAL.url[platform])
    for _, arch in ipairs(arches) do
        assert(resource.sha256[arch]:match("^[a-f0-9]+$") and #resource.sha256[arch] == 64)
        local url = section.source:gsub("${version}", section.latest.ref)
            :gsub("${arch_alias}", resource.arch_alias[arch])
        assert(url == templates[arch]:gsub("${tag}", "v" .. section.latest.ref)
            :gsub("${version}", section.latest.ref))
    end
    local count = 0
    for _ in pairs(resource.sha256) do count = count + 1 end
    assert(count == #arches)
end
assert(package.xpm.macosx == nil)
''', text=True, capture_output=True, check=True, timeout=15)


@pytest.mark.isolation
@pytest.mark.parametrize("check", [
    assert_no_exec_xvm, assert_no_bashrc_modification,
    assert_no_direct_path_modification, assert_no_direct_pkg_manager,
    assert_uses_new_api,
])
def test_isolation(check):
    check(PKG_FILE)


@pytest.mark.index
def test_register():
    assert_xim_add_succeeds(PKG_FILE)


def _shim(name):
    base = Path(xlings_home()) / "subos"
    for subos in dict.fromkeys((os.environ.get("XLINGS_TEST_SUBOS", "current"), "default")):
        executable = base / subos / "bin" / (name + (".exe" if os.name == "nt" else ""))
        if executable.is_file():
            return executable
    pytest.fail(f"Missing installed {name} shim under {base}")


@pytest.mark.lifecycle
def test_install():
    suffix = ".exe" if os.name == "nt" else ""
    installed_xlings = Path(xlings_home()) / "bin" / ("xlings" + suffix)
    executable = str(installed_xlings) if installed_xlings.is_file() else shutil.which("xlings")
    assert executable, "xlings executable is missing"
    env = os.environ.copy()
    subos = Path(xlings_home()) / "subos" / os.environ.get("XLINGS_TEST_SUBOS", "default")
    env["XLINGS_BIN"] = str(subos / "bin")
    env["XLINGS_SUBOS_LIB"] = str(subos / "lib")
    result = subprocess.run([executable, "install", under_test("ghorg", VERSION), "-y"],
                            env=env, capture_output=True, text=True, timeout=300)
    assert result.returncode == 0, result.stdout + result.stderr
    assert _shim("ghorg").is_file()
    assert _shim("git").is_file(), "The indexed Git runtime dependency must be installed"
    namespace = under_test("ghorg").split(":")[0]
    directory = Path(xlings_home()) / "data" / "xpkgs" / f"{namespace}-x-ghorg" / VERSION
    for name in ("ghorg" + suffix, "LICENSE", "README.md", "CHANGELOG.md"):
        assert (directory / name).is_file(), f"Missing payload file: {name}"


def _isolated_env(home):
    env = {key: value for key, value in os.environ.items()
           if not key.startswith(("GHORG_", "GITHUB_", "GITLAB_", "GIT_", "GH_"))}
    env.update(HOME=str(home), USERPROFILE=str(home), XDG_CONFIG_HOME=str(home / ".config"),
               GIT_CONFIG_NOSYSTEM="1", GIT_CONFIG_GLOBAL=os.devnull, GIT_TERMINAL_PROMPT="0")
    env["PATH"] = str(_shim("git").parent) + os.pathsep + env.get("PATH", "")
    return env


@pytest.mark.verify
def test_version(tmp_path):
    result = subprocess.run([str(_shim("ghorg")), "version"],
                            env=_isolated_env(tmp_path), capture_output=True,
                            text=True, check=True, timeout=20)
    assert "v" + VERSION in result.stdout


@pytest.mark.verify
def test_pull_fast_forwards_local_repository_and_preserves_dirty_worktree(tmp_path):
    """Exercise ghorg's Git subprocesses without a network, org or credentials."""
    env = _isolated_env(tmp_path)
    git = str(_shim("git"))

    def run(*args):
        return subprocess.run(list(args), env=env, capture_output=True, text=True,
                              check=True, timeout=30).stdout

    remote, seed, checkout = (tmp_path / name for name in ("remote.git", "seed", "checkout"))
    run(git, "init", "--bare", str(remote))
    run(git, "init", "-b", "main", str(seed))
    run(git, "-C", str(seed), "remote", "add", "origin", str(remote))

    def publish(contents):
        (seed / "data.txt").write_text(contents, encoding="utf-8")
        run(git, "-C", str(seed), "add", "data.txt")
        run(git, "-C", str(seed), "-c", "user.name=Package Test",
            "-c", "user.email=package-test@example.invalid", "commit", "-m", "update data")
        run(git, "-C", str(seed), "push", "-u", "origin", "main")

    publish("initial\n")
    run(git, "--git-dir", str(remote), "symbolic-ref", "HEAD", "refs/heads/main")
    run(git, "clone", str(remote), str(checkout))
    publish("updated\n")
    run(str(_shim("ghorg")), "pull", str(checkout), "--concurrency=1")
    assert (checkout / "data.txt").read_text(encoding="utf-8") == "updated\n"
    assert run(git, "-C", str(checkout), "rev-parse", "HEAD") == run(
        git, "-C", str(seed), "rev-parse", "HEAD")

    (checkout / "data.txt").write_text("local changes\n", encoding="utf-8")
    publish("remote change\n")
    previous = run(git, "-C", str(checkout), "rev-parse", "HEAD")
    run(str(_shim("ghorg")), "pull", str(checkout), "--concurrency=1")
    assert (checkout / "data.txt").read_text(encoding="utf-8") == "local changes\n"
    assert run(git, "-C", str(checkout), "rev-parse", "HEAD") == previous
    assert not (tmp_path / ".config" / "ghorg" / "conf.yaml").exists()
