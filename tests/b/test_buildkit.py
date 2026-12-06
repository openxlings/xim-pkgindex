"""Static and isolation checks for official Moby BuildKit binaries."""
import re

import pytest
from tests.lib.xpkg_parser import parse_xpkg
from tests.lib.assertions import (
    assert_config_registers_package_name,
    assert_no_bashrc_modification,
    assert_no_direct_path_modification,
    assert_no_direct_pkg_manager,
    assert_no_exec_xvm,
    assert_required_fields,
    assert_uses_new_api,
    assert_valid_spec,
    assert_valid_type,
    assert_valid_xvm_node_kinds,
)

PKG_FILE = "pkgs/b/buildkit.lua"
VERSION = "0.35.1"
ASSETS = {
    "x86_64": (
        "amd64",
        "b248c2b91698aafef11818fe8b681dc5e341581f7d5676709ff45ca1f29b0408",
    ),
    "aarch64": (
        "arm64",
        "46c7d1799250bd8b31266ed718715ab9d3464bad0455d5bfbe48e2eeb92ca965",
    ),
}


def _code(content: str) -> str:
    return "\n".join(
        line for line in content.splitlines() if not line.lstrip().startswith("--")
    )


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


@pytest.fixture(scope="module")
def code(meta):
    return _code(meta.raw_content)


class TestStatic:
    @pytest.mark.static
    def test_required_fields_and_spec(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)

    @pytest.mark.static
    def test_metadata_and_official_linux_resources(self, code):
        assert 'name = "buildkit"' in code
        assert 'status = "stable"' in code
        assert 'archs = {"x86_64", "aarch64"}' in code
        assert 'programs = {"buildctl", "buildkitd"}' in code
        assert 'linux = {' in code
        assert f'["latest"] = {{ ref = "{VERSION}" }}' in code
        for arch, (alias, digest) in ASSETS.items():
            assert f"buildkit-v${{version}}.linux-${{arch_alias}}.tar.gz" in code
            assert re.search(rf'{arch}\s*=\s*"{alias}"', code)
            assert re.search(rf'{arch}\s*=\s*"{digest}"', code)
        assert 'https://github.com/moby/buildkit/releases/download/v${version}/' in code
        assert "xlings-res" not in code
        assert '"XLINGS_RES"' not in code

    @pytest.mark.static
    def test_install_preserves_daemon_helpers_and_registers_cli(self, code, meta):
        assert 'local runtime_dir = archive:match("^(.*)/[^/]+$")' in code
        assert 'local source = runtime_dir .. "/bin"' in code
        assert 'os.mv(source .. "/" .. binary, dir .. "/bin/" .. binary)' in code
        for binary in (
            "buildctl", "buildkitd", "buildkit-runc", "buildkit-cni-bridge",
            "buildkit-cni-firewall", "buildkit-cni-host-local",
            "buildkit-cni-loopback", "buildkit-qemu-aarch64", "buildkit-qemu-arm",
            "buildkit-qemu-i386", "buildkit-qemu-ppc64le", "buildkit-qemu-riscv64",
            "buildkit-qemu-s390x",
        ):
            assert f'"{binary}"' in code
        assert 'xvm.add("buildctl", { bindir = bindir })' in code
        assert 'xvm.add("buildkitd", { bindir = bindir })' in code
        assert 'xvm.remove("buildctl")' in code
        assert 'xvm.remove("buildkitd")' in code
        assert_valid_xvm_node_kinds(meta)
        assert_config_registers_package_name(meta)

    @pytest.mark.static
    def test_hooks_use_supported_api(self):
        assert_uses_new_api(PKG_FILE)


class TestIsolation:
    @pytest.mark.isolation
    def test_no_host_side_effects(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
