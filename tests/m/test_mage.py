"""Mage metadata, isolation, and real Go task execution."""
import os
from pathlib import Path
import re
import shutil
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

PKG_FILE = "pkgs/m/mage.lua"
ROOT = Path(__file__).resolve().parents[2]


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
        assert_config_registers_package_name(meta)
        assert_no_typos(PKG_FILE)
        assert meta.spec == "2"
        assert meta.programs == ["mage"]
        assert meta.has_installed and meta.has_install and meta.has_uninstall

    @pytest.mark.static
    def test_matrix_checksums_and_updater_agree(self):
        lua = shutil.which("lua5.4") or shutil.which("lua")
        if not lua:
            pytest.skip("Lua interpreter is unavailable")
        script = r'''
import = function() end
dofile(arg[1])
assert(package.archs[1] == "x86_64" and package.archs[2] == "aarch64")
local auto = assert(package.extensions.autoupdate)
assert(auto.source == "https://github.com/magefile/mage/releases")
assert(auto.resources.GLOBAL.required == true)
assert(auto.resources.CN == nil)
local count = 0
for platform, upstream in pairs({linux="Linux", macosx="macOS", windows="Windows"}) do
    local section = assert(package.xpm[platform])
    local version = assert(section.latest.ref)
    local release = assert(section[version])
    assert(section.deps == nil, "Go must remain the project's explicit prerequisite")
    for arch, alias in pairs({x86_64="64bit", aarch64="ARM64"}) do
        assert(release.arch_alias[arch] == alias)
        local sha = assert(release.sha256[arch])
        assert(#sha == 64 and sha:match("^%x+$"))
        local extension = platform == "windows" and "zip" or "tar.gz"
        local expected = "https://github.com/magefile/mage/releases/download/v" .. version
            .. "/mage_" .. version .. "_" .. upstream .. "-" .. alias .. "." .. extension
        local source = section.source:gsub("%${version}", version):gsub("%${arch_alias}", alias)
        local update = auto.resources.GLOBAL.url[platform][arch]
            :gsub("%${tag}", "v" .. version):gsub("%${version}", version)
        assert(source == expected and update == expected, platform .. "/" .. arch)
        count = count + 1
    end
end
assert(count == 6)
'''
        result = subprocess.run(
            [lua, "-", str(ROOT / PKG_FILE)], input=script, cwd=ROOT,
            capture_output=True, text=True, timeout=15,
        )
        assert result.returncode == 0, result.stdout + result.stderr


class TestIsolation:
    @pytest.mark.isolation
    @pytest.mark.parametrize("check", [
        assert_no_exec_xvm,
        assert_no_bashrc_modification,
        assert_no_direct_path_modification,
        assert_uses_new_api,
        assert_no_direct_pkg_manager,
    ])
    def test_isolation(self, check):
        check(PKG_FILE)

    @pytest.mark.isolation
    def test_portable_api_boundary(self, meta):
        assert set(meta.imports) <= {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.system",
            "xim.libxpkg.xvm", "xim.pkgindex.payload",
        }
        assert not re.search(r"\b(?:path\.|os\.host\(|is_host\(|raise\(|try\s*\{)", meta.raw_content)


class TestIndex:
    @pytest.mark.index
    def test_register(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test("mage"), timeout=300)


@pytest.fixture
def mage_shim():
    suffix = ".exe" if os.name == "nt" else ""
    subos = Path(xlings_home()) / "subos"
    names = [os.environ.get("XLINGS_TEST_SUBOS", "current"), "default"]
    for name in names:
        shim = subos / name / "bin" / ("mage" + suffix)
        if shim.is_file():
            return shim
    pytest.fail(f"Missing installed Mage shim under {subos}")


@pytest.fixture
def task_project(tmp_path):
    project = tmp_path / "project"
    project.mkdir()
    (project / "go.mod").write_text("module example.test/mage-proof\n\ngo 1.18\n", encoding="utf-8")
    (project / "magefile.go").write_text(
        '//go:build mage\n\npackage main\n\nimport ("fmt"; "os")\n\n'
        '// Proof creates a harmless local artifact.\n'
        'func Proof() error {\n'
        '    if err := os.WriteFile("proof.txt", []byte("mage-task-ok\\n"), 0600); err != nil { return err }\n'
        '    fmt.Println("mage-task-ok")\n'
        '    return nil\n}\n',
        encoding="utf-8",
    )
    env = os.environ.copy()
    env.pop("MAGEFILE_GOCMD", None)
    env.update({
        "HOME": str(tmp_path / "home"),
        "USERPROFILE": str(tmp_path / "home"),
        "GOPATH": str(tmp_path / "gopath"),
        "GOCACHE": str(tmp_path / "gocache"),
        "MAGEFILE_CACHE": str(tmp_path / "magecache"),
        "GOENV": "off", "GOWORK": "off", "GOTOOLCHAIN": "local",
        "GOPROXY": "off", "GOSUMDB": "off", "GOFLAGS": "", "CGO_ENABLED": "0",
    })
    Path(env["HOME"]).mkdir()
    return project, env


def run_mage(shim, *args, cwd=None, env=None):
    return subprocess.run(
        [str(shim), *args], cwd=cwd, env=env,
        capture_output=True, text=True, encoding="utf-8", timeout=120,
    )


class TestVerify:
    @pytest.mark.verify
    def test_version(self, mage_shim):
        result = run_mage(mage_shim, "-version")
        assert result.returncode == 0, result.stdout + result.stderr
        assert re.search(r"Mage Build Tool v\d+\.\d+\.\d+", result.stdout)

    @pytest.mark.verify
    def test_real_go_task(self, mage_shim, task_project):
        project, env = task_project
        go = shutil.which("go")
        if not go:
            pytest.skip("Real-task verification requires a separately installed Go toolchain")
        compiler = subprocess.run([go, "version"], env=env, capture_output=True, text=True, timeout=15)
        assert compiler.returncode == 0 and "go version" in compiler.stdout, compiler.stdout + compiler.stderr
        result = run_mage(mage_shim, "-gocmd", go, "proof", cwd=project, env=env)
        assert result.returncode == 0, result.stdout + result.stderr
        assert "mage-task-ok" in result.stdout
        assert (project / "proof.txt").read_bytes() == b"mage-task-ok\n"

    @pytest.mark.verify
    def test_missing_go_reports_failure(self, mage_shim, task_project, tmp_path):
        project, env = task_project
        empty_path = tmp_path / "no-tools"
        empty_path.mkdir()
        env["PATH"] = str(empty_path)
        result = run_mage(mage_shim, "proof", cwd=project, env=env)
        output = (result.stdout + result.stderr).lower()
        assert result.returncode != 0, output
        assert "go" in output, output
        assert any(message in output for message in (
            "not found", "cannot find", "no such file", "could not find",
        )), output
        assert not (project / "proof.txt").exists()
