"""Rustic's official binary resources, isolation, and offline backup/restore."""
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

ROOT = Path(__file__).resolve().parents[2]
PKG_FILE = "pkgs/r/rustic.lua"
VERSION = "0.12.0"
# Downloaded archives match upstream SHA256 sidecars and release API digests.
RESOURCES = {
    ("linux", "x86_64"): ("unknown-linux-musl", "c7dc0772bb6e81f9acdcd7c2642c076c99455b20e3a57b2dfc1b7caee0035184"),
    ("linux", "aarch64"): ("unknown-linux-musl", "192d0701216edecba4d523b5ce0e1183b3904140791789ee4974bf70b41b483b"),
    ("macosx", "x86_64"): ("apple-darwin", "39e71b0c745a416de6258018e5a74cf5ee80749a6e14a55b686dd671d9ec529a"),
    ("macosx", "aarch64"): ("apple-darwin", "a8f7ddf306bdad9dca7670fba9a009509300190f84fe7fb8efde5997ccd37348"),
    ("windows", "x86_64"): ("pc-windows-msvc", "792bb1ecf32b9a01144f0316b5c1cb1e3e23fc20a8d9c2362e067d266e6ddfc9"),
}


def native_binary():
    assert os.environ.get("XLINGS_HOME"), "Native checks require an isolated XLINGS_HOME"
    suffix = ".exe" if os.name == "nt" else ""
    for subos in ("current", "default"):
        binary = Path(xlings_home()) / "subos" / subos / "bin" / ("rustic" + suffix)
        if binary.exists():
            return binary
    pytest.fail("Rustic's SubOS shim is missing")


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
        assert meta.programs == ["rustic"]
        assert meta.has_xvm_enable
        assert meta.has_installed and meta.has_install and meta.has_config and meta.has_uninstall

    @pytest.mark.static
    def test_official_resource_matrix_and_runtime(self):
        lua = shutil.which("lua5.4") or shutil.which("lua")
        if not lua:
            pytest.skip("Lua interpreter not installed")
        result = subprocess.run(
            [lua, "-", str(ROOT / PKG_FILE)],
            input='''
import = function() end
-- Evaluate metadata without invoking lifecycle hooks.
dofile(arg[1])
assert(package.archs[1] == "x86_64" and package.archs[2] == "aarch64")
assert(package.xpm.windows.deps.runtime[1] == "xim:vcruntime")
assert(not package.xpm.linux.deps)
for platform, entry in pairs(package.xpm) do
    assert(entry.latest.ref == "0.12.0")
    for arch, hash in pairs(entry[entry.latest.ref].sha256) do
        print(platform .. " " .. arch .. " " .. entry.source .. " " .. hash)
    end
end
''',
            text=True, capture_output=True, check=True, timeout=10,
        )
        actual = {}
        for line in result.stdout.splitlines():
            platform, arch, source, digest = line.split()
            url = source.replace("${version}", VERSION).replace("${arch}", arch)
            actual[platform, arch] = (url, digest)
        expected = {
            (platform, arch): (
                f"https://github.com/rustic-rs/rustic/releases/download/v{VERSION}/rustic-v{VERSION}-{arch}-{target}.tar.gz",
                digest,
            )
            for (platform, arch), (target, digest) in RESOURCES.items()
        }
        assert actual == expected

    @pytest.mark.static
    def test_payload_assertions_and_runtime_copy(self):
        code = (ROOT / PKG_FILE).read_text()
        assert 'payload.present(required_files("rustic"))' in code
        assert 'local windows = required_files("rustic.exe")' in code
        assert 'return windows ~= nil and payload.present(windows)' in code
        assert 'payload.require(assert(required_files(exe)' in code
        assert '"docs/rustic-user-docs.pdf"' in code
        assert 'if #dlls == 0 then return nil end' in code
        assert 'files[#files + 1] = dll:gsub(' in code
        assert not re.search(r'"(?:vcruntime140\w*|msvcp140\w*|concrt140|vccorlib140)\.dll"', code, re.I)
        assert 'pkginfo.dep_install_dir("xim:vcruntime")' in code
        assert 'fs.files(crt .. "/bin")' in code
        assert 'os.cp(dll, dir)' in code
        assert 'xvm.add("rustic", { bindir = pkginfo.install_dir() })' in code
        assert 'xvm.remove("rustic")' in code


class TestIsolation:
    @pytest.mark.isolation
    def test_subos_compliance(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)

    @pytest.mark.isolation
    def test_runtime_api_boundary_and_no_automatic_backups(self):
        meta = parse_xpkg(PKG_FILE)
        assert set(meta.imports) == {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.xvm", "xim.pkgindex.payload",
        }
        code = "\n".join(line for line in meta.raw_content.splitlines()
                         if not line.lstrip().startswith("--"))
        for forbidden in ("path.", "os.host", "os.arch", "os.curdir", "os.execv",
                          "os.files", "is_host", "raise(", "try {", "os.exec(",
                          "system.exec(", "io.open(", "os.getenv("):
            assert forbidden not in code
        assert not re.search(r"rustic\s+(init|backup|self-update)\b", code)


class TestIndex:
    @pytest.mark.index
    def test_register(self):
        assert os.environ.get("XLINGS_HOME"), "Use an isolated XLINGS_HOME"
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert os.environ.get("XLINGS_HOME"), "Use an isolated XLINGS_HOME"
        assert_install_succeeds(under_test("rustic", VERSION), timeout=120)
        assert native_binary().exists()


@pytest.fixture
def private_profile(tmp_path):
    env = {key: value for key, value in os.environ.items() if not key.startswith("RUSTIC_")}
    env.update({
        "HOME": str(tmp_path),
        "USERPROFILE": str(tmp_path),
        "XDG_CONFIG_HOME": str(tmp_path / "config"),
        "XDG_DATA_HOME": str(tmp_path / "data"),
        "XDG_CACHE_HOME": str(tmp_path / "cache"),
        "RUSTIC_PASSWORD": "test-only-offline-repository",
    })
    return env


class TestVerify:
    @pytest.mark.verify
    def test_version(self, private_profile):
        result = subprocess.run([str(native_binary()), "--version"], env=private_profile,
                                capture_output=True, text=True, check=True, timeout=10)
        assert result.stdout.strip() == f"rustic v{VERSION}"

    @pytest.mark.verify
    def test_offline_backup_and_restore(self, tmp_path, private_profile):
        source = tmp_path / "source"
        source.mkdir()
        content = b"rustic isolated backup round trip\n"
        (source / "payload.txt").write_bytes(content)
        command = [str(native_binary()), "--no-cache", "--no-progress",
                   "--repository", str(tmp_path / "repository")]
        for args in (["init"], ["backup", str(source)], ["check"],
                     ["restore", "latest", str(tmp_path / "restored"), "--no-ownership"]):
            subprocess.run(command + args, env=private_profile, cwd=tmp_path,
                           capture_output=True, text=True, check=True, timeout=20)
        restored = list((tmp_path / "restored").rglob("payload.txt"))
        assert len(restored) == 1
        assert restored[0].read_bytes() == content
