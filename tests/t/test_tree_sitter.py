"""Metadata, isolation, and offline CLI checks for tree-sitter."""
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
    assert_xvm_shim_exists,
)
from tests.lib.platform_utils import skip_if_not, under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "tree-sitter"
PKG_FILE = "pkgs/t/tree-sitter.lua"
VERSION = "0.27.2"
REPO = Path(__file__).resolve().parents[2]


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


def _shim():
    root = Path(xlings_home()) / "subos"
    selected = os.environ.get("XLINGS_TEST_SUBOS")
    names = [selected] if selected else ["current", "default"]
    executable = "tree-sitter.exe" if os.name == "nt" else "tree-sitter"
    for name in names:
        candidate = root / name / "bin" / executable
        if candidate.is_file():
            return candidate
    pytest.fail(f"tree-sitter shim is missing in {root}, subos={names}")


def _run(*args, cwd=None, env=None):
    return subprocess.run(
        [str(_shim()), *args], cwd=cwd, env=env, capture_output=True,
        text=True, encoding="utf-8", timeout=60,
    )


def _run_lua(script, *args):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter is unavailable")
    return subprocess.run(
        [lua, "-", *args], input=script, text=True, capture_output=True,
        check=True, timeout=20,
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
        assert meta.programs == [PKG]

    @pytest.mark.static
    def test_official_resource_matrix(self):
        _run_lua(
            r'''
import = function() end
dofile(arg[1])
assert(package.spec == "2" and package.name == "tree-sitter")
assert(package.ci == nil, "no unverified xlings-res mirror is declared")
assert(package.xvm_enable and package.programs[1] == "tree-sitter")
local version = arg[2]
local expected = {
  linux = {
    x86_64 = { alias = "x64", hash = "b4233ecc4f0e648d6d8ccc4bac96c00c712ca1a5eb1e0ca7197d29b750bffa6d", suffix = "linux-x64.zip" },
    aarch64 = { alias = "arm64", hash = "4598875d129dfef384b3d78da329b766f151c2f827404fb5f3363a135935d0d3", suffix = "linux-arm64.zip" },
  },
  macosx = {
    x86_64 = { alias = "x64", hash = "7a44003e536a9074fca2693d83af4d6e9a746b47049f9a6971e3bd91d55e2313", suffix = "macos-x64.zip" },
    aarch64 = { alias = "arm64", hash = "2f5645377a5f99ce0b019a316a9a2f17457a53d6f494eff437433db69b6fc363", suffix = "macos-arm64.zip" },
  },
  windows = {
    x86_64 = { alias = "x64", hash = "9a6dc00c08ed26e98c05481f08c6f83c5ff05c6756442aec2aff1800732ad3da", suffix = "windows-x64.zip" },
  },
}
local auto = assert(package.extensions.autoupdate)
assert(auto.source == "https://github.com/tree-sitter/tree-sitter/releases")
local urls = assert(auto.resources.GLOBAL.url)
for platform, arches in pairs(expected) do
  local section = assert(package.xpm[platform])
  assert(section.latest.ref == version)
  local entry = assert(section[version])
  assert(section.source and section.source.GLOBAL)
  assert(entry.sha256 and entry.arch_alias)
  for arch, spec in pairs(arches) do
    assert(entry.arch_alias[arch] == spec.alias)
    assert(entry.sha256[arch] == spec.hash)
    local xpm_url = section.source.GLOBAL:gsub("%${version}", version):gsub("%${arch_alias}", spec.alias)
    local auto_url = assert(urls[platform][arch]):gsub("%${tag}", "v" .. version)
    assert(xpm_url == auto_url and xpm_url:sub(-#spec.suffix) == spec.suffix)
  end
  for arch in pairs(entry.sha256) do assert(arches[arch], "unexpected architecture") end
end
assert(package.xpm.windows[version].aarch64 == nil)
assert(package.xpm.linux.deps.runtime[1] == "xim:glibc@>=2.39")
assert(package.xpm.linux.deps.runtime[2] == "xim:gcc-runtime@15.1.0")
assert(package.xpm.windows.deps.runtime[1] == "xim:vcruntime")
''',
            PKG_FILE,
            VERSION,
        )

    @pytest.mark.static
    def test_all_supported_hashes_are_unique(self, meta):
        hashes = re.findall(r'(?:x86_64|aarch64)\s*=\s*"([0-9a-f]{64})"', meta.raw_content)
        assert len(hashes) == 5
        assert len(set(hashes)) == len(hashes)

    @pytest.mark.static
    @pytest.mark.skipif(shutil.which("luac") is None, reason="no luac on this machine")
    def test_lua_syntax(self):
        result = subprocess.run(["luac", "-p", str(REPO / PKG_FILE)], capture_output=True, text=True)
        assert result.returncode == 0, result.stderr


class TestIsolation:
    @pytest.mark.isolation
    def test_subos_compliance(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)

    @pytest.mark.isolation
    def test_portable_lua_apis(self):
        source = Path(PKG_FILE).read_text(encoding="utf-8")
        assert set(re.findall(r'import\("([^"]+)"\)', source)) == {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.xvm",
            "xim.pkgindex.payload", "xim.pkgindex.shell",
        }
        assert not re.search(r"\b(?:path\.|is_host\(|os\.host\(|raise\()", source)
        assert "VCRUNTIME140" not in source


class TestIndex:
    @pytest.mark.index
    def test_register(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    @skip_if_not("linux")
    def test_install(self):
        assert_install_succeeds(under_test(PKG, VERSION), timeout=180)


class TestVerify:
    @pytest.mark.verify
    @skip_if_not("linux")
    def test_version_and_help(self):
        version = _run("--version")
        assert version.returncode == 0, version.stdout + version.stderr
        assert f"tree-sitter {VERSION}" in version.stdout
        help_result = _run("--help")
        assert help_result.returncode == 0, help_result.stdout + help_result.stderr
        assert "generate" in help_result.stdout
        assert "parse" in help_result.stdout

    @pytest.mark.verify
    @skip_if_not("linux")
    def test_offline_native_generation(self, tmp_path):
        home = tmp_path / "home"
        home.mkdir()
        config_home = home / "config"
        cache_home = home / "cache"
        tree_sitter_home = home / "tree-sitter"
        env = dict(
            os.environ,
            HOME=str(home),
            USERPROFILE=str(home),
            XDG_CONFIG_HOME=str(config_home),
            XDG_CACHE_HOME=str(cache_home),
            TREE_SITTER_DIR=str(tree_sitter_home),
        )
        config = subprocess.run(
            [str(_shim()), "init-config"], env=env, capture_output=True,
            text=True, encoding="utf-8", timeout=30,
        )
        assert config.returncode == 0, config.stdout + config.stderr
        config_file = tree_sitter_home / "config.json"
        assert config_file.is_file()
        assert json.loads(config_file.read_text(encoding="utf-8"))["parser-directories"]

        project = tmp_path / "grammar"
        project.mkdir()
        (project / "grammar.js").write_text(
            "module.exports = grammar({\n"
            "  name: 'mini',\n"
            "  rules: { source_file: $ => repeat(/[a-z]/) },\n"
            "});\n",
            encoding="utf-8",
        )
        generated = subprocess.run(
            [str(_shim()), "generate", "--no-parser", "--js-runtime", "native"],
            cwd=project, env=env, capture_output=True, text=True,
            encoding="utf-8", timeout=60,
        )
        assert generated.returncode == 0, generated.stdout + generated.stderr
        assert (project / "src" / "grammar.json").is_file()
        assert (project / "src" / "node-types.json").is_file()
        assert '"name": "mini"' in (project / "src" / "grammar.json").read_text(encoding="utf-8")

    @pytest.mark.verify
    @skip_if_not("linux")
    def test_payload_and_registration(self):
        assert_xvm_shim_exists(PKG)
        namespace = under_test(PKG, VERSION).split(":", 1)[0]
        directory = Path(xlings_home()) / "data" / "xpkgs" / f"{namespace}-x-{PKG}" / VERSION
        assert (directory / "tree-sitter").is_file()
        registry = _shim().parent.parent / ".xlings.json"
        workspace = json.loads(registry.read_text(encoding="utf-8"))["workspace"]
        assert workspace[PKG]["active"] in workspace[PKG]["installed"]
