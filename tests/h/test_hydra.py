"""Ory Hydra resources, isolation and offline shell-completion functionality."""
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
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "hydra"
VERSION = "26.2.0"
PKG_FILE = "pkgs/h/hydra.lua"
ROOT = Path(__file__).resolve().parents[2]
HASHES = {
    "linux": (
        "7b0bb4f5f25ea08b22694bc4a1d1319c7c94fea9c1b96ae2a1f2f0dbbf6bdfa9",
        "d7cb29a74b02b11912c5cd8b89c123173457769387873fa3d39039c9d8ab84e9",
    ),
    "macosx": (
        "15b491466154f1793c4c3f1b20b16cc5396ab8da4cbbde0bc33c954e12b70ffb",
        "f9e5bc605e43f750c298132b2c7650ffff18b6beb59a69e2d845509ce7afb7df",
    ),
    "windows": (
        "2ba6bd7f8353181cb6d5a2f91e434b7b56ac78556c715d41b25899ee6c5b0e96",
        "207e1c111f4ce9ff8217fa51d83bed3f33e08c31169d363e797d908370b5ec88",
    ),
}


def _xlings(*args):
    suffix = ".exe" if os.name == "nt" else ""
    binary = Path(xlings_home()) / "bin" / ("xlings" + suffix)
    command = str(binary) if binary.is_file() else shutil.which("xlings")
    assert command, "xlings is required for native checks"
    result = subprocess.run(
        [command, *args, "--agent"], capture_output=True, text=True,
        encoding="utf-8", errors="replace", timeout=180,
    )
    output = result.stdout + result.stderr
    assert result.returncode == 0 and "[error]" not in output.lower(), output
    return output


def _shim():
    suffix = ".exe" if os.name == "nt" else ""
    subos = os.environ.get("XLINGS_TEST_SUBOS", "default")
    return Path(xlings_home()) / "subos" / subos / "bin" / (PKG + suffix)


def _hydra(tmp_path, *args):
    shim = _shim()
    assert shim.is_file(), f"Missing Hydra shim: {shim}"
    env = dict(os.environ, HOME=str(tmp_path), USERPROFILE=str(tmp_path),
               XDG_CONFIG_HOME=str(tmp_path / "config"),
               XDG_CACHE_HOME=str(tmp_path / "cache"))
    return subprocess.run(
        [str(shim), *args], cwd=tmp_path, env=env, capture_output=True,
        text=True, encoding="utf-8", errors="replace", check=True, timeout=15,
    )


class TestStatic:
    @pytest.mark.static
    def test_metadata(self):
        meta = parse_xpkg(PKG_FILE)
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)
        assert_no_typos(PKG_FILE)
        assert meta.name == PKG and meta.spec == "2"
        assert meta.programs == [PKG]
        assert meta.has_installed and meta.has_install and meta.has_uninstall

    @pytest.mark.static
    def test_release_and_updater_matrix(self):
        lua = shutil.which("lua5.4") or shutil.which("lua")
        if not lua:
            pytest.skip("Lua interpreter is unavailable")
        result = subprocess.run(
            [lua, "-", str(ROOT / PKG_FILE)], input=r'''
function import() end
dofile(arg[1])
assert(#package.archs == 2 and package.archs[1] == "x86_64" and package.archs[2] == "aarch64")
assert(package.licenses[1] == "Apache-2.0")
local update = package.extensions.autoupdate
assert(update.source == "https://github.com/ory/hydra/releases")
assert(not update.resources.CN and package.ci.mirror)
for _, platform in ipairs({"linux", "macosx", "windows"}) do
    local source = package.xpm[platform]
    assert(source.latest.ref == "26.2.0" and not source.deps)
    local entry = source[source.latest.ref]
    for _, arch in ipairs(package.archs) do
        local url = source.source:gsub("%${version}", source.latest.ref)
            :gsub("%${arch_alias}", entry.arch_alias[arch])
        local future = update.resources.GLOBAL.url[platform][arch]
            :gsub("%${tag}", "v26.2.0"):gsub("%${version}", "26.2.0")
        assert(url == future)
        print(platform .. " " .. arch .. " " .. url .. " " .. entry.sha256[arch])
    end
end
''', capture_output=True, text=True, timeout=10,
        )
        assert result.returncode == 0, result.stdout + result.stderr
        expected = []
        for platform, hashes in HASHES.items():
            flavor = {"linux": "linux_static-nosqlite", "macosx": "macOS_static-nosqlite",
                      "windows": "windows"}[platform]
            ext = "zip" if platform == "windows" else "tar.gz"
            for arch, alias, digest in zip(("x86_64", "aarch64"), ("64bit", "arm64"), hashes):
                url = (f"https://github.com/ory/hydra/releases/download/v{VERSION}/"
                       f"hydra_{VERSION}-{flavor}_{alias}.{ext}")
                expected.append(f"{platform} {arch} {url} {digest}")
        assert result.stdout.splitlines() == expected


class TestIsolation:
    @pytest.mark.isolation
    def test_subos_compliance(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        meta = parse_xpkg(PKG_FILE)
        assert all(module.startswith("xim.libxpkg.") or module in
                   ("xim.pkgindex.payload", "xim.pkgindex.shell") for module in meta.imports)
        assert not re.search(r"\b(?:path\.|os\.host\(|os\.arch\(|os\.curdir\(|try\s*\{|raise\()",
                             meta.raw_content)
        assert 'shell.exec({ "hydra"' not in meta.raw_content
        assert 'xvm.add("hydra", { bindir = pkginfo.install_dir() })' in meta.raw_content


class TestIndex:
    @pytest.mark.index
    def test_register_and_search(self):
        _xlings("config", "--add-xpkg", str(ROOT / PKG_FILE))
        local_index = Path(xlings_home()) / "data" / "xim-pkgindex-local"
        shutil.copytree(ROOT / "libs", local_index / "libs", dirs_exist_ok=True)
        output = _xlings("search", PKG)
        assert re.search(r"\b(?:local|xim):hydra\b", output), output


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        _xlings("install", under_test(PKG, VERSION), "-y")
        suffix = ".exe" if os.name == "nt" else ""
        payloads = list((Path(xlings_home()) / "data" / "xpkgs").glob(
            f"*-x-hydra/{VERSION}/hydra{suffix}"))
        assert len(payloads) == 1 and payloads[0].stat().st_size > 0
        for name in ("LICENSE", "README.md", "CHANGELOG.md"):
            assert (payloads[0].parent / name).is_file()
        assert _shim().is_file()
        registry = _shim().parent.parent / ".xlings.json"
        node = json.loads(registry.read_text(encoding="utf-8"))["workspace"][PKG]
        assert node["active"] in node["installed"]
        assert node["active"] in (VERSION, "local:" + VERSION)


class TestVerify:
    @pytest.mark.verify
    def test_version(self, tmp_path):
        output = _hydra(tmp_path, "version").stdout
        assert re.search(r"Version:\s+v26\.2\.0\b", output), output
        assert "Git Hash:" in output and "Build Time:" in output

    @pytest.mark.verify
    def test_generated_shell_completions(self, tmp_path):
        # Hydra v26.2.0's resource/key creation commands require an admin API;
        # its offline interface is Cobra's documented completion generator.
        bash = _hydra(tmp_path, "completion", "bash").stdout
        assert "# bash completion V2 for hydra" in bash
        assert "__start_hydra()" in bash
        assert "complete -o default -F __start_hydra hydra" in bash
        powershell = _hydra(tmp_path, "completion", "powershell").stdout
        assert "# powershell completion for hydra" in powershell
        assert "Register-ArgumentCompleter -CommandName 'hydra' -ScriptBlock" in powershell

    @pytest.mark.verify
    def test_completion_command_content(self, tmp_path):
        # Exercise the generated script's dynamic completion endpoint too.
        output = _hydra(tmp_path, "__complete", "").stdout
        commands = {line.split("\t", 1)[0] for line in output.splitlines()}
        assert {"create", "serve", "perform", "introspect", "version", ":4"} <= commands
        output = _hydra(tmp_path, "__complete", "create", "").stdout
        assert "jwk\tCreate a JSON Web Key Set with a JSON Web Key" in output
        assert "oauth2-client\tCreate an OAuth 2.0 Client" in output
        assert output.rstrip().endswith(":4")


class TestUninstall:
    @pytest.mark.lifecycle
    def test_remove(self):
        _xlings("remove", under_test(PKG, VERSION), "-y")
        shim = _shim()
        assert not shim.exists() and not shim.is_symlink(), f"Leftover shim: {shim}"
        registry = shim.parent.parent / ".xlings.json"
        workspace = json.loads(registry.read_text(encoding="utf-8")).get("workspace") or {}
        assert PKG not in workspace
        assert not list((Path(xlings_home()) / "data" / "xpkgs").glob(
            f"*-x-hydra/{VERSION}/hydra*"))
