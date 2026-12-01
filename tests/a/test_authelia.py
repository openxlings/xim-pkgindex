"""Authelia metadata, isolation, runtime closure, and offline password hashing."""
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
from tests.lib.platform_utils import current_platform, under_test, xlings_home, xpkgs_dir
from tests.lib.xpkg_parser import parse_xpkg

PKG = "authelia"
PKG_FILE = "pkgs/a/authelia.lua"
VERSION = "4.39.28"
REPO = Path(__file__).resolve().parents[2]
PAYLOAD = {
    "authelia", "config.template.yml", "authelia.service", "authelia@.service",
    "authelia.sysusers.conf", "authelia.tmpfiles.conf", "authelia.tmpfiles.config.conf",
}


def _xlings(*args):
    binary = Path(xlings_home()) / "bin" / "xlings"
    command = str(binary) if binary.is_file() else shutil.which("xlings")
    assert command, "xlings is required for index and lifecycle checks"
    result = subprocess.run(
        [command, *args, "--agent"], capture_output=True, text=True, timeout=180,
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
        assert set(meta.platforms) == {"linux"}

    @pytest.mark.static
    def test_complete_official_resources(self):
        lua = shutil.which("lua5.4") or shutil.which("lua")
        if not lua:
            pytest.skip("Lua interpreter is unavailable")
        subprocess.run(
            [lua, "-", str(REPO / PKG_FILE), VERSION],
            input='''
import = function() end
dofile(arg[1])
local p, version = package.xpm.linux, arg[2]
assert(p.latest.ref == version)
assert(p.deps.runtime[1] == "xim:glibc@>=2.39")
assert(p.deps.build[1] == "xim:patchelf@0.19.3")
assert(#package.archs == 2)
local auto = package.extensions.autoupdate
assert(auto.source == package.repo .. "/releases")
assert(auto.resources.GLOBAL.required and auto.resources.CN == nil)
for _, arch in ipairs({"x86_64", "aarch64"}) do
    local v = p[version]
    local hash = assert(v.sha256[arch])
    assert(#hash == 64 and hash:match("^%x+$"))
    local url = p.source:gsub("%${version}", version)
        :gsub("%${arch_alias}", v.arch_alias[arch])
    local update = auto.resources.GLOBAL.url.linux[arch]
        :gsub("%${tag}", "v" .. version)
    assert(url == update)
end
''', text=True, capture_output=True, check=True, cwd=REPO, timeout=15,
        )


class TestIsolation:
    @pytest.mark.isolation
    def test_subos_compliance(self, meta):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        imports = set(re.findall(r'import\("([^"]+)"\)', meta.raw_content))
        assert imports <= {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.xvm",
            "xim.pkgindex.payload", "xim.pkgindex.shell",
        }
        assert not re.search(
            r'\b(?:path\.|is_host\(|os\.(?:host|arch|curdir|execv)\(|raise\()',
            meta.raw_content,
        )


class TestIndex:
    @pytest.mark.index
    def test_register_and_search(self):
        _xlings("config", "--add-xpkg", str(REPO / PKG_FILE))
        assert PKG in _xlings("search", PKG)


@pytest.mark.skipif(current_platform() != "linux", reason="Official Linux binaries only")
class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert "installed" in _xlings("install", under_test(PKG, VERSION), "--yes").lower()


@pytest.mark.skipif(current_platform() != "linux", reason="Official Linux binaries only")
class TestVerify:
    @staticmethod
    def _shim():
        home = Path(xlings_home()) / "subos"
        for name in ("current", "default"):
            candidate = home / name / "bin" / PKG
            if candidate.is_file():
                return candidate
        pytest.fail("Authelia shim is missing")

    @pytest.mark.verify
    def test_payload_and_runtime(self):
        assert_xvm_registered(PKG)
        roots = list(Path(xpkgs_dir()).glob(f"*-x-{PKG}/{VERSION}"))
        assert len(roots) == 1, roots
        root = roots[0]
        assert all((root / name).is_file() for name in PAYLOAD)
        assert os.access(root / PKG, os.X_OK)
        readelf = shutil.which("readelf")
        if readelf:
            program = subprocess.run(
                [readelf, "-l", str(root / PKG)], capture_output=True,
                text=True, check=True, timeout=15,
            ).stdout
            interpreter = re.search(r"Requesting program interpreter: ([^\]]+)", program)
            assert interpreter, program
            runtime = Path(interpreter.group(1))
            assert runtime.is_file(), runtime
            assert runtime.resolve().is_relative_to(Path(xpkgs_dir()).resolve()), runtime

    @pytest.mark.verify
    def test_version(self, tmp_path):
        result = subprocess.run(
            [str(self._shim()), "--version"], cwd=tmp_path, capture_output=True,
            text=True, check=True, timeout=15,
        )
        assert f"authelia version v{VERSION}" in result.stdout

    @pytest.mark.verify
    def test_offline_password_hash_roundtrip(self, tmp_path):
        command = str(self._shim())
        password = "xlings-offline-test"
        generated = subprocess.run(
            [command, "crypto", "hash", "generate", "pbkdf2", "--password", password],
            cwd=tmp_path, capture_output=True, text=True, check=True, timeout=15,
        )
        match = re.search(r"^Digest: (\$pbkdf2-sha512\$\S+)$", generated.stdout, re.M)
        assert match, generated.stdout + generated.stderr
        for candidate, expected in ((password, "matches"), ("incorrect-password", "does not match")):
            result = subprocess.run(
                [command, "crypto", "hash", "validate", "--password", candidate, "--", match.group(1)],
                cwd=tmp_path, capture_output=True, text=True, timeout=15,
            )
            assert expected in (result.stdout + result.stderr).lower(), result
        assert not list(tmp_path.iterdir()), "Offline crypto commands must not write configuration"
