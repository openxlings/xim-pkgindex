"""gosu integrity, xvm routing, and non-elevating current-user exec semantics."""
import hashlib
import json
import os
from pathlib import Path
import platform
import re
import shutil
import stat
import subprocess
import sys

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
    assert_xim_add_succeeds,
    assert_xvm_registered,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "gosu"
PKG_FILE = "pkgs/g/gosu.lua"
VERSION = "1.20"
HASHES = {
    "x86_64": "b1892636c281590f34bc63c1118f058cd9de66c4ea463772e3909672d8b302ac",
    "aarch64": "c216cb762520edb5ab0acb21cb9bc4bcc5f1544d365e8952a21514f04ea233ee",
}


def _xlings(*args):
    command = shutil.which("xlings")
    assert command, "xlings is required for index and lifecycle checks"
    result = subprocess.run(
        [command, *args], capture_output=True, text=True, timeout=180,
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
        assert_valid_xvm_node_kinds(meta)
        assert_config_registers_package_name(meta)
        assert_no_typos(PKG_FILE)
        assert set(meta.platforms) == {"linux"}
        assert meta.programs == [PKG]

    @pytest.mark.static
    def test_official_resources(self, meta):
        source = meta.raw_content
        assert 'licenses = {"Apache-2.0"}' in source
        assert 'archs = {"x86_64", "aarch64"}' in source
        assert f'["latest"] = {{ ref = "{VERSION}" }}' in source
        assert 'gosu-${arch_alias}' in source
        assert 'arch_alias = { x86_64 = "amd64", aarch64 = "arm64" }' in source
        assert set(re.findall(r'"([0-9a-f]{64})"', source)) == set(HASHES.values())


class TestIsolation:
    @pytest.mark.isolation
    def test_subos_compliance(self, meta):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        assert not re.search(r"\b(?:path\.|is_host\(|os\.host\(|raise\()", meta.raw_content)
        assert set(meta.imports) <= {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.xvm",
            "xim.pkgindex.payload", "xim.pkgindex.shell",
        }


class TestIndex:
    @pytest.mark.index
    def test_xim_add(self):
        assert_xim_add_succeeds(PKG_FILE)


@pytest.fixture(scope="module")
def installed_gosu():
    if platform.system() != "Linux" or platform.machine() not in HASHES:
        pytest.skip("official recipe supports Linux x86_64/aarch64")
    package = under_test(PKG, VERSION)
    _xlings("install", package, "--yes", "--agent")
    home = Path(xlings_home())
    subos = home / "subos" / os.environ.get("XLINGS_TEST_SUBOS", "current")
    shim = subos / "bin" / PKG
    namespace = package.split(":", 1)[0]
    directory = home / "data" / "xpkgs" / f"{namespace}-x-{PKG}" / VERSION
    try:
        yield directory / PKG, shim, subos
    finally:
        _xlings("remove", package, "--yes", "--agent")
        assert not directory.exists(), f"payload remains after uninstall: {directory}"
        assert not os.path.lexists(shim), f"shim remains after uninstall: {shim}"
        workspace = json.loads((subos / ".xlings.json").read_text()).get("workspace") or {}
        assert PKG not in workspace, f"gosu registration leaked: {workspace[PKG]}"


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_installed_payload_integrity_and_permissions(self, installed_gosu):
        binary, shim, _ = installed_gosu
        assert binary.is_file(), f"missing installed raw executable: {binary}"
        assert hashlib.sha256(binary.read_bytes()).hexdigest() == HASHES[platform.machine()]
        assert stat.S_IMODE(binary.stat().st_mode) == 0o755
        assert shim.is_file(), f"missing xvm route: {shim}"


class TestVerify:
    @pytest.mark.verify
    def test_version_through_xvm(self, installed_gosu, monkeypatch):
        _, shim, subos = installed_gosu
        result = subprocess.run([str(shim), "--version"], capture_output=True, text=True, timeout=15)
        assert result.returncode == 0, result.stderr
        assert re.match(r"^1\.20 \(go[^ ]+ on linux/(amd64|arm64); gc\)\s*$", result.stdout)
        monkeypatch.setenv("XLINGS_TEST_SUBOS", subos.name)
        assert_xvm_registered(PKG)

    @pytest.mark.verify
    def test_current_user_exec_permission_boundary(self, installed_gosu):
        _, shim, _ = installed_gosu
        identity = f"{os.getuid()}:{os.getgid()}"
        child = "import os,sys; print('gosu-child:%s:%s' % (os.getuid(),os.getgid())); sys.exit(37)"
        result = subprocess.run(
            [str(shim), identity, sys.executable, "-c", child],
            capture_output=True, text=True, timeout=15,
        )
        if os.geteuid() == 0:
            assert result.returncode == 37, result.stderr
            assert result.stdout.strip() == f"gosu-child:{identity}"
        else:
            # Upstream unconditionally calls setgroups, even for the same UID.
            # Ordinary non-root users must fail safely, without executing child.
            assert result.returncode == 1, result.stderr
            assert result.stdout == ""
            assert result.stderr.strip() == (
                f"error: failed switching to '{identity}': operation not permitted"
            )
