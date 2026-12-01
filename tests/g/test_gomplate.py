"""Gomplate metadata, isolation and offline JSON/CSV template rendering."""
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

PKG = "gomplate"
PKG_FILE = "pkgs/g/gomplate.lua"
REPO = Path(__file__).resolve().parents[2]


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
        assert meta.programs == [PKG]
        assert set(meta.platforms) == {"linux", "macosx", "windows"}

    @pytest.mark.static
    def test_resource_matrix(self):
        lua = shutil.which("lua5.4") or shutil.which("lua")
        if not lua:
            pytest.skip("Lua interpreter is unavailable")
        subprocess.run(
            [lua, "-", PKG_FILE], cwd=REPO, check=True, text=True,
            capture_output=True, input=r'''
import = function() end
assert(loadfile(arg[1]))()
local targets = {
    linux = {os="linux", arches={x86_64="amd64", aarch64="arm64"}},
    macosx = {os="darwin", arches={x86_64="amd64", aarch64="arm64"}},
    windows = {os="windows", arches={x86_64="amd64"}},
}
local au = package.extensions.autoupdate
assert(au.source == package.repo .. "/releases")
assert(au.resources.CN == nil)
for platform, target in pairs(targets) do
    local section = assert(package.xpm[platform])
    local entry = assert(section[section.latest.ref])
    assert(type(section.latest.ref) == "string")
    assert(section.deps == nil)
    for arch, alias in pairs(target.arches) do
        assert(entry.arch_alias[arch] == alias)
        local digest = assert(entry.sha256[arch])
        assert(#digest == 64 and digest:match("^[0-9a-f]+$"))
        local resolved = section.source:gsub("%${version}", section.latest.ref):gsub("%${arch_alias}", alias)
        local suffix = platform == "windows" and ".exe" or ""
        local tag = "v" .. section.latest.ref
        assert(resolved == package.repo .. "/releases/download/" .. tag .. "/gomplate_" .. target.os .. "-" .. alias .. suffix)
        assert(au.resources.GLOBAL.url[platform][arch]:gsub("%${tag}", tag) == resolved)
    end
    for arch in pairs(entry.sha256) do assert(target.arches[arch]) end
end
assert(package.xpm.windows[package.xpm.windows.latest.ref].sha256.aarch64 == nil)
''',
        )


class TestIsolation:
    @pytest.mark.isolation
    def test_hooks(self, meta):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        imports = re.findall(r'import\("([^\"]+)"\)', meta.raw_content)
        assert all(name.startswith("xim.libxpkg.") or name == "xim.pkgindex.payload" for name in imports)
        assert not re.search(r"\b(?:path\.|is_host\(|os\.host\(|raise\()", meta.raw_content)


class TestIndex:
    @pytest.mark.index
    def test_add(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test(PKG), timeout=180)


@pytest.fixture
def render(tmp_path):
    suffix = ".exe" if os.name == "nt" else ""
    subos = os.environ.get("XLINGS_TEST_SUBOS", "current")
    shim = Path(xlings_home()) / "subos" / subos / "bin" / (PKG + suffix)
    assert shim.is_file(), f"Missing isolated shim: {shim}"
    home = tmp_path / "home"
    home.mkdir()
    config = tmp_path / "gomplate.yaml"
    config.write_text("{}\n", encoding="utf-8")
    env = {key: value for key, value in os.environ.items() if not key.startswith("GOMPLATE_")}
    for key in ("HOME", "USERPROFILE", "XDG_CONFIG_HOME", "XDG_DATA_HOME", "XDG_CACHE_HOME", "APPDATA", "LOCALAPPDATA"):
        env[key] = str(home)

    def run(*args):
        return subprocess.run(
            [str(shim), "--config", str(config), *args], cwd=tmp_path,
            env=env, capture_output=True, text=True, encoding="utf-8", timeout=20,
        )

    return run


class TestVerify:
    @pytest.mark.verify
    def test_json_context_and_file_output(self, render, tmp_path):
        (tmp_path / "person.json").write_text(
            json.dumps({"name": "Ada", "tools": ["json", "csv"]}), encoding="utf-8",
        )
        (tmp_path / "input.tmpl").write_text(
            '{{ strings.ToUpper .person.name }}:{{ range .person.tools }} [{{ . }}]{{ end }}\n',
            encoding="utf-8",
        )
        result = render("-c", "person=person.json", "-f", "input.tmpl", "-o", "rendered.txt")
        assert result.returncode == 0, result.stderr
        assert result.stdout == ""
        assert (tmp_path / "rendered.txt").read_text(encoding="utf-8") == "ADA: [json] [csv]\n"

    @pytest.mark.verify
    def test_csv_datasource_transformation(self, render, tmp_path):
        (tmp_path / "people.csv").write_text('name,role\nAda,engineer\n"Grace, Hopper",admiral\n', encoding="utf-8")
        template = '{{ range $i, $row := (datasource "people") }}{{ if $i }}{{ index $row 0 }}={{ strings.ToUpper (index $row 1) }}{{ "\\n" }}{{ end }}{{ end }}'
        result = render("-d", "people=people.csv", "-i", template)
        assert result.returncode == 0, result.stderr
        assert result.stdout == "Ada=ENGINEER\nGrace, Hopper=ADMIRAL\n"

    @pytest.mark.verify
    def test_invalid_template_fails(self, render):
        result = render("-i", "{{ if }}")
        assert result.returncode != 0
        assert "missing value for if" in result.stderr.lower()
        assert result.stdout == ""
