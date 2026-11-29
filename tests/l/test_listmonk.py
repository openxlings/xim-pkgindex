"""Listmonk contracts and offline-only CLI verification; never start the server."""
import os
from pathlib import Path
import re
import shutil
import subprocess
import tomllib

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

PKG = "listmonk"
PKG_FILE = "pkgs/l/listmonk.lua"
VERSION = "6.2.0"
REPO = Path(__file__).resolve().parents[2]
HASHES = {
    ("linux", "x86_64"): "ce78c89d8aac0df3ffe0e110b008e7bb5dae13e6ad0c57b43aa7094971e8698e",
    ("linux", "aarch64"): "7e8f77dcdd2caf83b4b7774ecc44de7cea6852596084a4a2b5aab15464a45549",
    ("macosx", "x86_64"): "e74d487d0a0b231b58eb9cccd55a62bf31047f3838ddfb8c4ca0872ec6a675d4",
    ("macosx", "aarch64"): "692ebcbec722319c1d0c7705ea0d7191e1be38e8ec40b417f2f9210fbe4c601b",
    ("windows", "x86_64"): "4c05f28d267d4e9cfb85e1ab9ba32cde50954ac5715472721a5325cd0a39880e",
    ("windows", "aarch64"): "ccc163bb93277d4e0d589596757ea79f9676b4208efe14c45e0b8a143ffb0a3a",
}


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_metadata(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_no_typos(PKG_FILE)
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)
        assert meta.spec == "2"
        assert meta.name == PKG
        assert meta.programs == [PKG]
        assert set(meta.platforms) == {"linux", "macosx", "windows"}
        assert meta.has_installed and meta.has_install and meta.has_config and meta.has_uninstall

    @pytest.mark.static
    def test_official_stable_resources(self):
        lua = shutil.which("lua5.4") or shutil.which("lua")
        if not lua:
            pytest.skip("Lua interpreter unavailable")
        result = subprocess.run(
            [lua, "-", str(REPO / PKG_FILE)],
            input='''
import = function() end
dofile(arg[1])
assert(package.licenses[1] == "AGPL-3.0")
assert(#package.archs == 2)
assert(package.archs[1] == "x86_64" and package.archs[2] == "aarch64")
assert(package.extensions == nil, "stable releases are manually reviewed")
for _, platform in ipairs({"linux", "macosx", "windows"}) do
    local section = assert(package.xpm[platform])
    assert(not section.deps, "PostgreSQL is user-managed, not an implicit local server")
    local version = assert(section.latest.ref)
    local release = assert(section[version])
    local count = 0
    for _ in pairs(release.sha256) do count = count + 1 end
    assert(count == 2)
    for _, arch in ipairs(package.archs) do
        local url = section.source:gsub("%${version}", version)
            :gsub("%${arch_alias}", assert(release.arch_alias[arch]))
        print(table.concat({platform, arch, version, url, assert(release.sha256[arch])}, "\t"))
    end
end
''',
            cwd=REPO, text=True, capture_output=True, check=True, timeout=10,
        )
        rows = [line.split("\t") for line in result.stdout.splitlines()]
        assert len(rows) == 6
        for platform, arch, version, url, digest in rows:
            assert version == VERSION
            upstream_os = "darwin" if platform == "macosx" else platform
            upstream_arch = {"x86_64": "amd64", "aarch64": "arm64"}[arch]
            assert url == (
                f"https://github.com/knadh/listmonk/releases/download/v{VERSION}/"
                f"listmonk_{VERSION}_{upstream_os}_{upstream_arch}.tar.gz"
            )
            assert digest == HASHES[(platform, arch)]


class TestIsolation:
    @pytest.mark.isolation
    @pytest.mark.parametrize("check", [
        assert_no_exec_xvm, assert_no_bashrc_modification,
        assert_no_direct_path_modification, assert_no_direct_pkg_manager,
        assert_uses_new_api,
    ])
    def test_isolation(self, check):
        check(PKG_FILE)

    @pytest.mark.isolation
    def test_api_and_server_boundary(self, meta):
        assert set(meta.imports) == {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.system",
            "xim.libxpkg.xvm", "xim.pkgindex.payload", "xim.pkgindex.shell",
            "xim.pkgindex.winpath",
        }
        assert not re.search(r"\b(?:path\.|is_host\(|os\.host\(|raise\()", meta.raw_content)
        assert not re.search(r'["\']--(?:install|upgrade|passive)["\']', meta.raw_content)
        assert '"--new-config", "--config", sample' in meta.raw_content
        assert 'payload.require(required_files())' in meta.raw_content
        assert 'payload.present(required_files())' in meta.raw_content
        assert 'xvm.remove("listmonk")' in meta.raw_content


class TestIndex:
    @pytest.mark.index
    def test_register(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test(PKG, VERSION), timeout=180)


def installed_paths():
    home = Path(xlings_home())
    subos = os.environ.get("XLINGS_TEST_SUBOS", "current")
    bindir = home / "subos" / subos / "bin"
    if not bindir.is_dir():
        bindir = home / "subos" / "default" / "bin"
    exe = "listmonk.exe" if os.name == "nt" else "listmonk"
    namespace = under_test(PKG).split(":", 1)[0]
    version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
    return bindir / exe, home / "data" / "xpkgs" / f"{namespace}-x-{PKG}" / version


def offline_run(shim, args, tmp_path):
    env = {k: v for k, v in os.environ.items() if not k.startswith("LISTMONK_")}
    env.update(HOME=str(tmp_path), USERPROFILE=str(tmp_path))
    return subprocess.run(
        [str(shim), *args], cwd=tmp_path, env=env,
        stdin=subprocess.DEVNULL, capture_output=True, text=True,
        encoding="utf-8", timeout=15,
    )


class TestVerify:
    @pytest.mark.verify
    def test_payload_and_sample(self):
        shim, directory = installed_paths()
        assert shim.is_file(), f"Missing shim: {shim}"
        for name in ("listmonk.exe" if os.name == "nt" else "listmonk", "LICENSE", "README.md", "config.toml.sample"):
            assert (directory / name).is_file(), f"Missing installed payload: {name}"
        assert "GNU AFFERO GENERAL PUBLIC LICENSE" in (directory / "LICENSE").read_text(encoding="utf-8")
        sample = tomllib.loads((directory / "config.toml.sample").read_text(encoding="utf-8"))
        assert sample["app"]["address"] == "localhost:9000"
        assert sample["db"]["database"] == "listmonk"
        assert sample["db"]["port"] == 5432

    @pytest.mark.verify
    @pytest.mark.parametrize(("args", "expected"), [
        (("--version",), "v6.2.0"),
        (("--help",), "generate sample config file"),
    ])
    def test_offline_cli(self, tmp_path, args, expected):
        shim, _ = installed_paths()
        result = offline_run(shim, args, tmp_path)
        output = result.stdout + result.stderr
        assert result.returncode == 0, output
        assert expected in output, output
        assert not list(tmp_path.iterdir()), "Read-only commands must not create state"

    @pytest.mark.verify
    def test_generate_config_without_database(self, tmp_path):
        shim, _ = installed_paths()
        sample = tmp_path / "config.toml"
        result = offline_run(shim, ("--new-config", "--config", str(sample)), tmp_path)
        assert result.returncode == 0, result.stdout + result.stderr
        config = tomllib.loads(sample.read_text(encoding="utf-8"))
        assert config["app"]["address"] == "localhost:9000"
        assert config["db"]["port"] == 5432
        assert config["db"]["database"] == "listmonk"
        assert list(tmp_path.iterdir()) == [sample]
        original = sample.read_bytes()
        again = offline_run(shim, ("--new-config", "--config", str(sample)), tmp_path)
        assert again.returncode != 0, "Existing configuration must never be overwritten"
        assert sample.read_bytes() == original
