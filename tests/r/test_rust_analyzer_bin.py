"""Standalone rust-analyzer: isolated installation and toolchain-free parsing."""
import json
import os
from pathlib import Path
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

ROOT = Path(__file__).resolve().parents[2]
PKG_FILE = "pkgs/r/rust-analyzer-bin.lua"
VERSION = "2026-11-30"


def native_binary():
    assert os.environ.get("XLINGS_HOME"), "Use an isolated XLINGS_HOME"
    filename = "rust-analyzer.exe" if os.name == "nt" else "rust-analyzer"
    for subos in ("current", "default"):
        binary = Path(xlings_home()) / "subos" / subos / "bin" / filename
        if binary.exists():
            return binary
    pytest.fail("The rust-analyzer SubOS shim is missing")


class TestStatic:
    @pytest.mark.static
    def test_metadata_and_hooks(self):
        meta = parse_xpkg(PKG_FILE)
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_no_typos(PKG_FILE)
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)
        assert meta.spec == "2"
        assert set(meta.platforms) == {"linux", "macosx", "windows"}
        assert meta.programs == ["rust-analyzer"]
        assert meta.has_installed and meta.has_install and meta.has_config and meta.has_uninstall

    @pytest.mark.static
    @pytest.mark.parametrize("namespace", ["xim", "local", "custom"])
    def test_uninstall_preserves_toolchain_registration(self, namespace):
        lua = shutil.which("lua5.4") or shutil.which("lua")
        if not lua:
            pytest.skip("Lua interpreter not installed")
        # Exercise the hook contract with a second provider already registered.
        # A bare remove(name) would delete its rustup proxy as well.
        script = r'''
import = function() end
dofile(arg[1])
local ns = arg[2]
local prefix = ns == "xim" and "" or ns .. ":"
local root = prefix .. "2026-11-30"
local key = root .. "-standalone"
local registrations = { ["rust-toolchain"] = true }
pkginfo = {
    version = function() return "2026-11-30" end,
    install_dir = function() return "/sandbox/data/xpkgs/" .. ns .. "-x-rust-analyzer-bin/2026-11-30" end,
}
xvm = {
    add = function(name, opt)
        if name == "rust-analyzer-bin" then
            assert(opt.type == "group")
            registrations[root] = true
        else
            assert(name == "rust-analyzer")
            assert(opt.bindir == pkginfo.install_dir())
            assert(opt.version == "2026-11-30-standalone")
            assert(opt.binding == "rust-analyzer-bin@2026-11-30")
            registrations[key] = true
        end
    end,
    remove = function(name, version)
        assert((name == "rust-analyzer" and version == key)
            or (name == "rust-analyzer-bin" and version == root))
        registrations[version] = nil
    end,
}
assert(config())
assert(registrations[key])
assert(uninstall())
assert(not registrations[key])
assert(not registrations[root])
assert(registrations["rust-toolchain"])
'''
        subprocess.run([lua, "-", str(ROOT / PKG_FILE), namespace], input=script,
                       text=True, capture_output=True, check=True, timeout=10)


class TestIsolation:
    @pytest.mark.isolation
    @pytest.mark.parametrize("assertion", [
        assert_no_exec_xvm,
        assert_no_bashrc_modification,
        assert_no_direct_path_modification,
        assert_no_direct_pkg_manager,
        assert_uses_new_api,
    ])
    def test_isolation(self, assertion):
        assertion(PKG_FILE)


class TestIndex:
    @pytest.mark.index
    def test_register(self):
        assert os.environ.get("XLINGS_HOME"), "Use an isolated XLINGS_HOME"
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert os.environ.get("XLINGS_HOME"), "Use an isolated XLINGS_HOME"
        assert_install_succeeds(under_test("rust-analyzer-bin", VERSION), timeout=180)
        assert native_binary().exists()


@pytest.fixture
def offline_profile(tmp_path):
    env = os.environ.copy()
    env.update({
        "HOME": str(tmp_path),
        "USERPROFILE": str(tmp_path),
        "XDG_CONFIG_HOME": str(tmp_path / "config"),
        "XDG_CACHE_HOME": str(tmp_path / "cache"),
        "CARGO_HOME": str(tmp_path / "cargo"),
        "RUSTUP_HOME": str(tmp_path / "rustup"),
        "RUSTUP_AUTO_INSTALL": "0",
    })
    return env


class TestVerify:
    @pytest.mark.verify
    def test_version(self, offline_profile):
        result = subprocess.run([str(native_binary()), "--version"], env=offline_profile,
                                text=True, capture_output=True, check=True, timeout=10)
        # Some official targets append their commit/date provenance.
        assert result.stdout.split()[:2] == ["rust-analyzer", "0.3.3138-standalone"]

    @pytest.mark.verify
    def test_offline_rust_parse(self, tmp_path, offline_profile):
        # This CLI parses stdin, without Cargo, rustc, rust-src or a project.
        source = "fn answer() -> u32 { 6 * 7 }\n"
        result = subprocess.run([str(native_binary()), "parse", "--json"],
                                input=source, env=offline_profile, cwd=tmp_path,
                                text=True, capture_output=True, check=True, timeout=15)
        tree = json.loads(result.stdout)
        assert tree["kind"] == "SOURCE_FILE"
        functions = [node for node in tree["children"] if node["kind"] == "FN"]
        assert len(functions) == 1

        def descendants(node):
            yield node
            for child in node.get("children", []):
                yield from descendants(child)

        nodes = list(descendants(functions[0]))
        assert "BIN_EXPR" in {node["kind"] for node in nodes}
        tokens = [node["text"] for node in nodes if node["type"] == "Token"]
        assert "answer" in tokens
        assert "u32" in tokens
        assert [token for token in tokens if token in {"6", "*", "7"}] == ["6", "*", "7"]
        assert not (tmp_path / "rustup").exists()
        assert not (tmp_path / "cargo").exists()
