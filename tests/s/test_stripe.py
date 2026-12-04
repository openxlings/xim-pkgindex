"""Stripe CLI metadata, isolation, and authenticated-free completion generation."""
import os
from pathlib import Path
import re
import shutil
import subprocess

import pytest

from tests.lib.xpkg_parser import parse_xpkg
from tests.lib.assertions import (
    assert_required_fields,
    assert_valid_spec,
    assert_valid_type,
    assert_no_typos,
    assert_config_registers_package_name,
    assert_valid_xvm_node_kinds,
    assert_no_exec_xvm,
    assert_no_bashrc_modification,
    assert_no_direct_path_modification,
    assert_uses_new_api,
    assert_no_direct_pkg_manager,
    assert_xvm_registered,
)
from tests.lib.platform_utils import under_test, xlings_home

PKG = "stripe"
PKG_FILE = "pkgs/s/stripe.lua"
VERSION = "1.55.20"
REPO = Path(__file__).resolve().parents[2]


def _run_xlings(*args):
    suffix = ".exe" if os.name == "nt" else ""
    binary = Path(xlings_home()) / "bin" / ("xlings" + suffix)
    command = str(binary) if binary.is_file() else shutil.which("xlings")
    assert command, "xlings is required for index and lifecycle checks"
    result = subprocess.run(
        [command, *args], capture_output=True, text=True, encoding="utf-8",
        errors="replace", timeout=180,
    )
    output = result.stdout + result.stderr
    assert result.returncode == 0 and "[error]" not in output.lower(), output
    return output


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

    @pytest.mark.static
    def test_resource_matrix(self, meta):
        assert set(meta.platforms) == {"linux", "macosx", "windows"}
        lua = shutil.which("lua5.4") or shutil.which("lua")
        assert lua, "Lua is required to evaluate the resource matrix"
        result = subprocess.run(
            [lua, "-", PKG_FILE], cwd=REPO, text=True, capture_output=True,
            input=r'''
import = function() end
dofile(arg[1])
for platform, arches in pairs({
    linux = {"x86_64", "aarch64"}, macosx = {"x86_64", "aarch64"},
    windows = {"x86_64"},
}) do
    local p = assert(package.xpm[platform])
    local version = assert(p.latest.ref)
    local entry = assert(p[version])
    local count = 0
    for _ in pairs(entry) do count = count + 1 end
    assert(count == #arches)
    for _, arch in ipairs(arches) do
        local resource = assert(entry[arch])
        assert(#resource.sha256 == 64 and resource.sha256:match("^%x+$"))
        local template = package.extensions.autoupdate.resources.GLOBAL.url[platform][arch]
        assert(template:gsub("%${tag}", "v" .. version):gsub("%${version}", version) == resource.url)
    end
end
''',
        )
        assert result.returncode == 0, result.stdout + result.stderr


class TestIsolation:
    @pytest.mark.isolation
    def test_subos_isolation(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)

    @pytest.mark.isolation
    def test_portable_api_boundary(self):
        src = (REPO / PKG_FILE).read_text(encoding="utf-8")
        assert set(re.findall(r'import\("([^"]+)"\)', src)) <= {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.xvm",
            "xim.pkgindex.payload", "xim.pkgindex.shell",
        }
        assert not re.search(r'\b(?:path\.|is_host\(|os\.host\(|raise\()', src)


class TestIndex:
    @pytest.mark.index
    def test_register(self):
        _run_xlings("config", "--add-xpkg", str(REPO / PKG_FILE), "--agent")


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        _run_xlings("install", under_test(PKG), "--yes", "--agent")


class TestVerify:
    def _run_stripe(self, tmp_path, *args):
        suffix = ".exe" if os.name == "nt" else ""
        base = Path(xlings_home()) / "subos"
        subos = os.environ.get("XLINGS_TEST_SUBOS", "current")
        bindir = base / subos / "bin"
        if not bindir.is_dir() and subos == "current":
            bindir = base / "default" / "bin"
        shim = bindir / ("stripe" + suffix)
        assert shim.is_file(), f"Missing installed shim: {shim}"
        env = os.environ.copy()
        for key in list(env):
            if key.startswith("STRIPE_"):
                del env[key]
        env.update(HOME=str(tmp_path), USERPROFILE=str(tmp_path),
                   XDG_CONFIG_HOME=str(tmp_path / "config"))
        result = subprocess.run(
            [str(shim), "--config", str(tmp_path / "stripe.toml"), *args],
            capture_output=True, text=True, encoding="utf-8", errors="replace",
            timeout=20, cwd=tmp_path, env=env,
        )
        assert result.returncode == 0, result.stdout + result.stderr
        return result.stdout

    @pytest.mark.verify
    def test_version(self, tmp_path):
        expected = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        assert expected in self._run_stripe(tmp_path, "--version")

    @pytest.mark.verify
    def test_xvm_registered(self, monkeypatch):
        if not os.environ.get("XLINGS_TEST_SUBOS"):
            monkeypatch.setenv("XLINGS_TEST_SUBOS", "current")
        assert_xvm_registered("stripe")

    @pytest.mark.verify
    def test_offline_bash_completion(self, tmp_path):
        out = self._run_stripe(
            tmp_path, "completion", "--shell", "bash", "--write-to-stdout",
        )
        assert "__start_stripe()" in out
        assert "complete -o default -F __start_stripe stripe" in out
        assert "payment_intents" in out
        assert "listen" in out
        # --write-to-stdout must not scatter completion scripts into HOME.
        assert not (tmp_path / ".stripe").exists()
