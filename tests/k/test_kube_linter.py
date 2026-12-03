"""KubeLinter metadata, isolation and offline manifest diagnostics."""
import json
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
    assert_xvm_registered,
)
from tests.lib.platform_utils import under_test, xlings_home, xpkgs_dir
from tests.lib.xpkg_parser import parse_xpkg

PKG = "kube-linter"
PKG_FILE = "pkgs/k/kube-linter.lua"
VERSION = "0.8.3"
ROOT = Path(__file__).resolve().parents[2]


def _xlings(*args, timeout=180):
    suffix = ".exe" if os.name == "nt" else ""
    binary = Path(xlings_home()) / "bin" / ("xlings" + suffix)
    command = str(binary) if binary.is_file() else shutil.which("xlings")
    assert command, "xlings is required for index and lifecycle checks"
    result = subprocess.run(
        [command, *args, "--agent"], capture_output=True, text=True,
        encoding="utf-8", errors="replace", timeout=timeout,
    )
    output = result.stdout + result.stderr
    assert result.returncode == 0 and "[error]" not in output.lower(), output
    return output


def _run(*args):
    subos = Path(xlings_home()) / "subos"
    bindir = subos / os.environ.get("XLINGS_TEST_SUBOS", "current") / "bin"
    if not bindir.is_dir():
        bindir = subos / "default" / "bin"
    shim = bindir / (PKG + (".exe" if os.name == "nt" else ""))
    assert shim.is_file(), f"Missing kube-linter shim: {shim}"
    return subprocess.run(
        [str(shim), *args], capture_output=True, text=True,
        encoding="utf-8", errors="replace", timeout=30,
    )


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_metadata(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert meta.spec == "2"
        assert_valid_type(meta)
        assert_no_typos(PKG_FILE)
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)
        assert meta.programs == [PKG]

    @pytest.mark.static
    def test_complete_resources_and_autoupdate(self, meta):
        assert set(meta.platforms) == {"linux", "macosx", "windows"}
        lua = shutil.which("lua5.4") or shutil.which("lua")
        if not lua:
            pytest.skip("Lua interpreter is unavailable")
        result = subprocess.run(
            [lua, "-", str(ROOT / PKG_FILE), VERSION],
            input='''
import = function() end
dofile(arg[1])
local auto = assert(package.extensions.autoupdate)
assert(auto.source == package.repo .. "/releases")
assert(auto.resources.GLOBAL.required == true)
assert(auto.resources.CN == nil)
assert(package.ci.mirror == true)
for _, platform in ipairs({"linux", "macosx", "windows"}) do
    local p = assert(package.xpm[platform])
    assert(p.latest.ref == arg[2])
    local version = assert(p[arg[2]])
    local count = 0
    for _ in pairs(version) do count = count + 1 end
    assert(count == 2)
    for _, arch in ipairs({"x86_64", "aarch64"}) do
        local resource = assert(version[arch])
        assert(#resource.sha256 == 64 and resource.sha256:match("^%x+$"))
        local update = assert(auto.resources.GLOBAL.url[platform][arch])
            :gsub("%${tag}", "v" .. arg[2])
        assert(resource.url == update, platform .. "/" .. arch)
    end
end
''', text=True, capture_output=True, timeout=15,
        )
        assert result.returncode == 0, result.stdout + result.stderr


class TestIsolation:
    @pytest.mark.isolation
    def test_no_host_mutations(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)

    @pytest.mark.isolation
    def test_only_supported_apis(self, meta):
        assert all(name.startswith("xim.libxpkg.") or name in {
            "xim.pkgindex.payload", "xim.pkgindex.winpath",
        } for name in meta.imports)
        assert not re.search(
            r"\bpath\.|\bos\.(?:host|arch|curdir|files|execv)\s*\(|\braise\s*\(|\btry\s*\{",
            meta.raw_content,
        )


class TestIndex:
    @pytest.mark.index
    def test_register_and_search(self):
        _xlings("config", "--add-xpkg", str(ROOT / PKG_FILE), timeout=45)
        assert PKG in _xlings("search", PKG)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        _xlings("install", under_test(PKG, version), "-y")


class TestVerify:
    @pytest.mark.verify
    def test_version_payload_and_registration(self):
        version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        result = _run("version")
        assert result.returncode == 0, result.stdout + result.stderr
        assert version in result.stdout
        executable = PKG + (".exe" if os.name == "nt" else "")
        roots = list(Path(xpkgs_dir()).glob(f"*-x-{PKG}/{version}"))
        assert any(all((root / name).is_file() for name in (
            executable, "LICENSE", "README.md",
        )) for root in roots), roots
        assert_xvm_registered(PKG)

    @pytest.mark.verify
    @pytest.mark.parametrize("privileged,expected_code", [(False, 0), (True, 1)])
    def test_offline_privileged_container_lint(self, tmp_path, privileged, expected_code):
        manifest = tmp_path / "pod.yaml"
        manifest.write_text(
            "apiVersion: v1\nkind: Pod\nmetadata:\n  name: offline-test\n"
            "spec:\n  containers:\n    - name: app\n      image: nginx:1.27\n"
            "      securityContext:\n        privileged: "
            + str(privileged).lower() + "\n", encoding="utf-8",
        )
        result = _run(
            "lint", str(manifest), "--do-not-auto-add-defaults",
            "--include", "privileged-container", "--format", "json",
            "--fail-if-no-objects-found",
        )
        assert result.returncode == expected_code, result.stdout + result.stderr
        diagnostics = json.loads(result.stdout)
        reports = diagnostics.get("Reports") or []
        if privileged:
            assert any(report["Check"] == "privileged-container" for report in reports)
        else:
            assert not reports, diagnostics
