"""Tests for the OpenCodeReview CLI package."""
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile

import pytest

from tests.lib.assertions import (
    assert_config_registers_package_name,
    assert_install_succeeds,
    assert_no_bashrc_modification,
    assert_no_direct_path_modification,
    assert_no_direct_pkg_manager,
    assert_no_exec_xvm,
    assert_no_typos,
    assert_platform_supported,
    assert_required_fields,
    assert_uses_new_api,
    assert_valid_spec,
    assert_valid_type,
    assert_valid_xvm_node_kinds,
    assert_xim_add_succeeds,
    assert_xvm_registered,
)
from tests.lib.platform_utils import skip_if_not, under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "opencodereview"
PKG_FILE = "pkgs/o/opencodereview.lua"
VERSION = "1.14.6"
REPO_ROOT = Path(__file__).resolve().parents[2]


def _run_lua(script, *args):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter is unavailable")
    return subprocess.run(
        [lua, "-", *args], input=script, text=True, capture_output=True, check=True,
    ).stdout


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_required_fields(self, meta):
        assert_required_fields(meta)

    @pytest.mark.static
    def test_valid_spec(self, meta):
        assert_valid_spec(meta)
        assert meta.spec == "2"

    @pytest.mark.static
    def test_valid_type(self, meta):
        assert_valid_type(meta)

    @pytest.mark.static
    def test_no_typos(self):
        assert_no_typos(PKG_FILE)

    @pytest.mark.static
    def test_xvm_registration_contract(self, meta):
        assert_valid_xvm_node_kinds(meta)
        assert_config_registers_package_name(meta)
        assert meta.programs == ["ocr"]

    @pytest.mark.static
    def test_supported_platforms(self, meta):
        for platform in ("linux", "macosx", "windows"):
            assert_platform_supported(meta, platform)

    @pytest.mark.static
    def test_assets_hashes_and_update_templates(self):
        _run_lua(
            r'''
function import() end
assert(loadfile(arg[1]))()
assert(package.name == "opencodereview")
assert(package.xpm.linux.deps.runtime[1] == "xim:git@>=2.41.0")
assert(package.xpm.windows.deps.runtime[1] == "xim:git@>=2.41.0")
assert(package.xpm.macosx.deps == nil, "xim:git has no macOS build")
local auto = assert(package.extensions.autoupdate)
assert(auto.source == "https://github.com/alibaba/open-code-review/releases")
local aliases = { x86_64 = "amd64", aarch64 = "arm64" }
local names = {
    linux = "opencodereview-linux-",
    macosx = "opencodereview-darwin-",
    windows = "opencodereview-windows-",
}
for _, platform in ipairs({"linux", "macosx", "windows"}) do
    local section = assert(package.xpm[platform])
    assert(section.latest.ref == "1.14.6")
    if platform ~= "macosx" then
        assert(section.deps.runtime[1] == "xim:git@>=2.41.0")
    end
    local entry = assert(section["1.14.6"])
    for arch, alias in pairs(aliases) do
        local resource = assert(entry[arch], platform .. "/" .. arch .. " missing")
        assert(resource.url:find("/v1.14.6/" .. names[platform] .. alias, 1, true))
        assert(#resource.sha256 == 64 and resource.sha256:match("^[0-9a-f]+$"))
        local template = assert(auto.resources.GLOBAL.url[platform][arch])
        assert(template:find("${tag}", 1, true))
        assert(template:find(names[platform] .. alias, 1, true))
        assert(template:find("${arch_alias}", 1, true) == nil)
    end
end
''',
            str(REPO_ROOT / PKG_FILE),
        )


class TestIndex:
    @pytest.mark.index
    def test_xim_add(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestIsolation:
    @pytest.mark.isolation
    def test_no_exec_xvm(self):
        assert_no_exec_xvm(PKG_FILE)

    @pytest.mark.isolation
    def test_no_bashrc(self):
        assert_no_bashrc_modification(PKG_FILE)

    @pytest.mark.isolation
    def test_no_path_modification(self):
        assert_no_direct_path_modification(PKG_FILE)

    @pytest.mark.isolation
    def test_new_api(self):
        assert_uses_new_api(PKG_FILE)

    @pytest.mark.isolation
    def test_no_direct_pkg_manager(self):
        assert_no_direct_pkg_manager(PKG_FILE)

    @pytest.mark.isolation
    def test_portable_lua_api(self):
        src = (REPO_ROOT / PKG_FILE).read_text(encoding="utf-8")
        assert set(re.findall(r'import\("([^"]+)"\)', src)) <= {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.xvm",
        }
        assert not re.search(r'\b(?:path\.|is_host\(|os\.host\(|raise\()', src)


class TestLifecycle:
    @pytest.mark.lifecycle
    @skip_if_not("linux")
    def test_install(self):
        assert_install_succeeds(under_test(PKG), timeout=180)


class TestVerify:
    def _ocr_bin(self):
        suffix = ".exe" if os.name == "nt" else ""
        subos = os.environ.get("XLINGS_TEST_SUBOS", "current")
        shim = Path(xlings_home()) / "subos" / subos / "bin" / ("ocr" + suffix)
        if shim.is_file():
            return str(shim)
        found = shutil.which("ocr")
        if found:
            return found
        stores = Path(xlings_home()) / "data" / "xpkgs"
        for namespace in ("xim", "local"):
            binaries = sorted((stores / f"{namespace}-x-opencodereview").glob(f"*/ocr{suffix}"))
            if binaries:
                return str(binaries[-1])
        pytest.fail(f"Missing installed ocr executable in {stores}")

    @pytest.mark.verify
    @skip_if_not("linux")
    def test_version(self):
        proc = subprocess.run([self._ocr_bin(), "version"], capture_output=True, text=True, check=True, timeout=15)
        assert VERSION in proc.stdout

    @pytest.mark.verify
    @skip_if_not("linux")
    def test_delegation_rules_without_model(self):
        with tempfile.TemporaryDirectory(prefix="ocr-fixture-") as temp:
            repo = Path(temp)
            subprocess.run(["git", "init", "-q", str(repo)], check=True, timeout=15)
            subprocess.run(["git", "-C", str(repo), "config", "user.name", "OCR test"], check=True)
            subprocess.run(["git", "-C", str(repo), "config", "user.email", "ocr-test@example.invalid"], check=True)
            (repo / "main.go").write_text("package main\n\nfunc main() {}\n", encoding="utf-8")
            subprocess.run(["git", "-C", str(repo), "add", "main.go"], check=True)
            subprocess.run(["git", "-C", str(repo), "commit", "-qm", "fixture"], check=True, timeout=15)
            proc = subprocess.run(
                [self._ocr_bin(), "delegate", "rule", "--repo", str(repo), "main.go"],
                capture_output=True, text=True, check=True, timeout=30,
            )
            assert "Go Review Principles" in proc.stdout
            assert "main.go" in proc.stdout

    @pytest.mark.verify
    @skip_if_not("linux")
    def test_xvm_registered(self):
        assert_xvm_registered(PKG)

