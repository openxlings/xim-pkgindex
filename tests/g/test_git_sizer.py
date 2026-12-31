"""git-sizer resources, SubOS isolation, and deterministic offline analysis."""
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile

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
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xlings_client import client_version
from tests.lib.xpkg_parser import parse_xpkg

PKG = "git-sizer"
PKG_FILE = "pkgs/g/git-sizer.lua"
VERSION = "1.6.0"
ROOT = Path(__file__).resolve().parents[2]
SUPPORTED = pytest.mark.skipif(
    sys.platform not in ("linux", "win32"),
    reason="No managed macOS Git dependency exists in the index",
)


def _run(args, **kwargs):
    result = subprocess.run(
        [str(arg) for arg in args], capture_output=True, text=True,
        encoding="utf-8", errors="replace", timeout=240, **kwargs,
    )
    output = result.stdout + result.stderr
    assert result.returncode == 0 and "[error]" not in output.lower(), output
    return result.stdout


def _xlings(*args):
    suffix = ".exe" if os.name == "nt" else ""
    binary = Path(xlings_home()) / "bin" / ("xlings" + suffix)
    command = str(binary) if binary.is_file() else shutil.which("xlings")
    assert command, "xlings is required for index/lifecycle checks"
    return _run([command, *args], cwd=tempfile.gettempdir())


def _shim(name=PKG):
    suffix = ".exe" if os.name == "nt" else ""
    subos = os.environ.get("XLINGS_TEST_SUBOS")
    for candidate in ([subos] if subos else ["current", "default"]):
        binary = Path(xlings_home()) / "subos" / candidate / "bin" / (name + suffix)
        if binary.is_file():
            return binary
    pytest.fail(f"Missing managed {name} shim")


class TestStatic:
    @pytest.mark.static
    def test_metadata(self):
        meta = parse_xpkg(PKG_FILE)
        for check in (assert_required_fields, assert_valid_spec, assert_valid_type,
                      assert_config_registers_package_name, assert_valid_xvm_node_kinds):
            check(meta)
        assert_no_typos(PKG_FILE)
        assert meta.spec == "2" and meta.name == PKG
        assert set(meta.platforms) == {"linux", "windows"}

    @pytest.mark.static
    def test_native_resource_matrix(self):
        lua = shutil.which("lua5.4") or shutil.which("lua")
        assert lua, "Lua is required to evaluate recipe resources"
        _run([lua, "-", str(ROOT / PKG_FILE)], input=r'''
function import() end
assert(loadfile(arg[1]))()
assert(#package.archs == 1 and package.archs[1] == "x86_64")
local hashes = {
    linux = "392d01906c0e787c2bdc9e6e8b172a7e2004cb36c0ae592f15f00fc81bc88862",
    windows = "f730701270ef9a16cc9f3bd27074f80e517d10e88f50493f643abad8415352c0",
}
assert(package.xpm.macosx == nil)
for platform, hash in pairs(hashes) do
    local p = assert(package.xpm[platform])
    assert(#p.deps.runtime == 1 and p.deps.runtime[1] == "xim:git")
    local version = assert(p.latest.ref)
    assert(version == "1.6.0")
    local entry = assert(p[version])
    assert(entry.arch_alias.x86_64 == "amd64")
    assert(entry.sha256.x86_64 == hash)
    assert(entry.sha256.aarch64 == nil)
    local url = package.xpm.source:gsub("%${version}", version)
        :gsub("%${os}", platform):gsub("%${arch_alias}", entry.arch_alias.x86_64)
    assert(url == "https://github.com/github/git-sizer/releases/download/v1.6.0/"
        .. "git-sizer-1.6.0-" .. platform .. "-amd64.zip")
end
''')


class TestIsolation:
    @pytest.mark.isolation
    @pytest.mark.parametrize("check", [
        assert_no_exec_xvm, assert_no_bashrc_modification,
        assert_no_direct_path_modification, assert_no_direct_pkg_manager,
        assert_uses_new_api,
    ])
    def test_subos_boundaries(self, check):
        check(PKG_FILE)


class TestIndex:
    @pytest.mark.index
    def test_register_and_search(self):
        _xlings("config", "--add-xpkg", str(ROOT / PKG_FILE))
        local_index = Path(xlings_home()) / "data" / "xim-pkgindex-local"
        shutil.copytree(ROOT / "libs", local_index / "libs", dirs_exist_ok=True)
        assert re.search(r"\b(?:local|xim):git-sizer\b", _xlings("search", PKG)), PKG


@SUPPORTED
class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        _xlings("install", under_test(PKG, version), "-y", "--agent")
        assert _shim().is_file() and _shim("git").is_file()
        assert PKG in _xlings("list", PKG, "--agent")


@SUPPORTED
class TestVerify:
    @pytest.mark.verify
    def test_version_and_help(self, tmp_path):
        expected = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        assert re.search(r"\bgit-sizer release v?" + re.escape(expected) + r"\b",
                         _run([_shim(), "--version"], cwd=tmp_path))
        assert "--json" in _run([_shim(), "--help"], cwd=tmp_path)

    @pytest.mark.verify
    def test_offline_repository_metrics(self, tmp_path):
        if os.name == "nt" and client_version() < (2026, 12, 31, 1):
            pytest.skip("an earlier xlings starts the Git it is bound to from a directory of links, where Git for Windows does not find itself")
        git = _shim("git")
        sizer = _shim()
        global_config = tmp_path / "empty.gitconfig"
        global_config.write_text("", encoding="utf-8")
        env = {key: value for key, value in os.environ.items() if not key.startswith("GIT_")}
        env.update({
            "GIT_CONFIG_NOSYSTEM": "1",
            "GIT_CONFIG_GLOBAL": str(global_config),
            "GIT_TERMINAL_PROMPT": "0",
            "GIT_AUTHOR_DATE": "2000-01-01T00:00:00+00:00",
            "GIT_COMMITTER_DATE": "2000-01-01T00:00:00+00:00",
            # The analyzed program must use xim:git, never the host's Git.
            "PATH": str(git.parent),
        })
        repo = tmp_path / "repository"
        repo.mkdir()

        def run(binary, *args):
            return _run([binary, *args], cwd=repo, env=env)

        run(git, "init", "--quiet", ".")
        content = b"hello git-sizer\n"
        (repo / "hello.txt").write_bytes(content)
        run(git, "add", "hello.txt")
        run(git, "-c", "user.name=Package Test", "-c", "user.email=test@example.invalid",
            "-c", "commit.gpgsign=false", "commit", "--quiet", "-m", "fixture")
        metrics = json.loads(run(sizer, "--json", "--json-version=1", "--no-progress"))
        assert metrics["unique_commit_count"] == 1
        assert metrics["unique_tree_count"] == 1
        assert metrics["unique_blob_count"] == 1
        assert metrics["unique_blob_size"] == len(content)
        assert metrics["max_blob_size"] == len(content)
        assert metrics["max_history_depth"] == 1
        assert run(git, "remote").strip() == ""

    @pytest.mark.verify
    def test_payload_and_registration(self):
        version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        roots = list((Path(xlings_home()) / "data" / "xpkgs").glob(f"*-x-{PKG}/{version}"))
        assert len(roots) == 1, roots
        suffix = ".exe" if os.name == "nt" else ""
        for name in (PKG + suffix, "LICENSE.md", "LICENSE-spf13-pflag", "README.md"):
            assert (roots[0] / name).is_file(), name
        subos = _shim().parent.parent
        workspace = json.loads((subos / ".xlings.json").read_text(encoding="utf-8"))["workspace"]
        assert PKG in workspace and "git" in workspace


@SUPPORTED
class TestUninstall:
    @pytest.mark.lifecycle
    def test_remove_and_cleanup(self):
        shim = _shim()
        _xlings("remove", under_test(PKG), "-y", "--agent")
        assert not shim.exists() and not shim.is_symlink(), f"Leftover shim: {shim}"
        for config in (Path(xlings_home()) / "subos").glob("*/.xlings.json"):
            workspace = json.loads(config.read_text(encoding="utf-8")).get("workspace") or {}
            assert PKG not in workspace, f"Leftover registration: {config}"
        assert not list((Path(xlings_home()) / "data" / "xpkgs").glob(f"*-x-{PKG}/*/git-sizer*"))
