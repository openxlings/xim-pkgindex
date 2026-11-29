"""Metadata, isolation and real CLI checks for Astral's ty."""
import json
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

PKG = "ty"
PKG_FILE = "pkgs/t/ty.lua"
VERSION = "0.0.113"


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


def _shim():
    root = Path(xlings_home()) / "subos"
    selected = os.environ.get("XLINGS_TEST_SUBOS")
    names = [selected] if selected else ["current", "default"]
    executable = "ty.exe" if os.name == "nt" else "ty"
    for name in names:
        candidate = root / name / "bin" / executable
        if candidate.is_file():
            return candidate
    pytest.fail(f"ty shim is missing in {root}, subos={names}")


def _run(*args, cwd=None):
    return subprocess.run(
        [str(_shim()), *args], cwd=cwd, capture_output=True, text=True,
        encoding="utf-8", timeout=30,
    )


class TestStatic:
    @pytest.mark.static
    def test_metadata(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert meta.spec == "2"
        assert_valid_type(meta)
        assert_valid_xvm_node_kinds(meta)
        assert_config_registers_package_name(meta)
        assert_no_typos(PKG_FILE)

    @pytest.mark.static
    def test_official_resource_matrix(self):
        lua = shutil.which("lua5.4") or shutil.which("lua")
        if not lua:
            pytest.skip("Lua interpreter is unavailable")
        subprocess.run(
            [lua, "-", PKG_FILE, VERSION], check=True, text=True,
            capture_output=True, input='''
import = function() end
dofile(arg[1])
local version = arg[2]
assert(package.xvm_enable and package.programs[1] == "ty")
for platform, arches in pairs({
    linux = {"x86_64", "aarch64"},
    macosx = {"x86_64", "aarch64"},
    windows = {"x86_64"},
}) do
    local section = assert(package.xpm[platform])
    assert(section.latest.ref == version)
    assert(section.deps == nil)
    local entry = assert(section[version])
    assert(entry.url == nil and entry.sha256 == nil, "no architecture fallback")
    for _, arch in ipairs(arches) do
        local resource = assert(entry[arch])
        assert(resource.url:find("https://github.com/astral-sh/ty/releases/download/" .. version .. "/ty-" .. arch, 1, true) == 1)
        assert(#resource.sha256 == 64 and resource.sha256:match("^%x+$"))
        if platform == "linux" then
            assert(resource.url:match("%-unknown%-linux%-musl%.tar%.gz$"))
        end
    end
end
-- ARM64 MSVC imports VCRUNTIME140.dll, unavailable from the x64-only runtime.
assert(package.xpm.windows[version].aarch64 == nil)
''',
        )


class TestIsolation:
    @pytest.mark.isolation
    def test_subos_compliance(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)

    @pytest.mark.isolation
    def test_portable_apis(self):
        source = Path(PKG_FILE).read_text(encoding="utf-8")
        assert set(re.findall(r'import\("([^"]+)"\)', source)) == {
            "xim.libxpkg.pkginfo", "xim.libxpkg.xvm", "xim.pkgindex.payload",
        }
        assert not re.search(r'\b(?:path\.|is_host\(|os\.host\(|raise\()', source)


class TestIndex:
    @pytest.mark.index
    def test_register(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test(PKG, VERSION))


class TestVerify:
    @pytest.mark.verify
    def test_version_and_help(self):
        version = _run("--version")
        assert version.returncode == 0, version.stdout + version.stderr
        assert f"ty {VERSION}" in version.stdout
        help_result = _run("--help")
        assert help_result.returncode == 0, help_result.stdout + help_result.stderr
        assert "check" in help_result.stdout
        assert "server" in help_result.stdout

    @pytest.mark.verify
    def test_payload_license_and_registration(self):
        namespace = under_test(PKG).split(":", 1)[0]
        directory = Path(xlings_home()) / "data" / "xpkgs" / f"{namespace}-x-{PKG}" / VERSION
        executable = "ty.exe" if os.name == "nt" else "ty"
        assert (directory / executable).is_file()
        license_text = (directory / "LICENSE").read_text(encoding="utf-8")
        assert "MIT License" in license_text
        assert "Copyright (c) 2025 Astral Software Inc." in license_text
        registry = _shim().parent.parent / ".xlings.json"
        workspace = json.loads(registry.read_text(encoding="utf-8"))["workspace"]
        node = workspace[PKG]
        assert node["active"] in node["installed"]
        assert VERSION in node["active"]

    @pytest.mark.verify
    def test_real_type_check(self, tmp_path):
        sample = tmp_path / "sample.py"
        config = tmp_path / "ty.toml"
        config.write_text("", encoding="utf-8")
        sample.write_text("answer: int = 42\n", encoding="utf-8")
        good = _run("check", "--config-file", str(config), "--python-version", "3.12", str(sample), cwd=tmp_path)
        assert good.returncode == 0, good.stdout + good.stderr
        sample.write_text('answer: int = "not an integer"\n', encoding="utf-8")
        bad = _run("check", "--config-file", str(config), "--python-version", "3.12", str(sample), cwd=tmp_path)
        assert bad.returncode == 1, bad.stdout + bad.stderr
        assert "invalid-assignment" in bad.stdout + bad.stderr
        assert "sample.py" in bad.stdout + bad.stderr
