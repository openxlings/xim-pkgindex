"""tssh's isolated package lifecycle and offline SSH configuration handling."""
import json
import os
import re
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
from tests.lib.platform_utils import under_test
from tests.lib.xpkg_parser import parse_xpkg

PKG = "tssh"
PKG_FILE = "pkgs/t/tssh.lua"
VERSION = "0.1.28"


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
        assert meta.has_installed and meta.has_install
        assert meta.has_config and meta.has_uninstall


class TestIsolation:
    @pytest.mark.isolation
    @pytest.mark.parametrize("assertion", [
        assert_no_exec_xvm,
        assert_no_bashrc_modification,
        assert_no_direct_path_modification,
        assert_uses_new_api,
        assert_no_direct_pkg_manager,
    ])
    def test_subos_compliance(self, assertion):
        assertion(PKG_FILE)

    @pytest.mark.isolation
    def test_portable_hook_api(self, meta):
        assert all(
            module.startswith("xim.libxpkg.") or module == "xim.pkgindex.payload"
            for module in meta.imports
        )
        assert not re.search(
            r"\b(?:path\.|os\.(?:host|arch|curdir|exists|execv)\(|raise\(|try\s*\{)",
            meta.raw_content,
        )


class TestIndex:
    @pytest.mark.index
    def test_register(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test(PKG, VERSION))


@pytest.fixture
def isolated_env(tmp_path):
    return {
        **os.environ,
        "HOME": str(tmp_path),
        "USERPROFILE": str(tmp_path),
        "XDG_CONFIG_HOME": str(tmp_path / "config"),
        "APPDATA": str(tmp_path / "config"),
    }


def run_tssh(args, env):
    return subprocess.run(
        ["tssh", *args], env=env, stdin=subprocess.DEVNULL,
        capture_output=True, text=True, encoding="utf-8", timeout=15, check=True,
    ).stdout


class TestVerify:
    @pytest.mark.verify
    def test_version(self, isolated_env):
        assert VERSION in run_tssh(["-v"], isolated_env)

    @pytest.mark.verify
    def test_help(self, isolated_env):
        output = run_tssh(["--help"], isolated_env)
        assert "--list-hosts" in output
        assert "configfile" in output

    @pytest.mark.verify
    def test_config_aliases_and_first_match(self, tmp_path, isolated_env):
        config = tmp_path / "ssh_config"
        original = (
            "Host lab alias\n"
            "  HostName 192.0.2.42\n"
            "  User fixture-user\n"
            "  Port 2222\n"
            "Host lab\n"
            "  User must-not-override\n"
            "Host *\n"
            "  User fallback-user\n"
            "  Port 22\n"
            "Host ignored-*\n"
            "  HostName 192.0.2.99\n"
        )
        config.write_text(original, encoding="utf-8")
        hosts = json.loads(run_tssh(["-F", str(config), "--list-hosts"], isolated_env))
        assert [host["Alias"] for host in hosts] == ["lab", "alias"]
        for host in hosts:
            assert (host["Host"], host["User"], host["Port"]) == (
                "192.0.2.42", "fixture-user", "2222",
            )
        assert config.read_text(encoding="utf-8") == original

    @pytest.mark.verify
    def test_command_line_overrides_config(self, tmp_path, isolated_env):
        config = tmp_path / "ssh_config"
        config.write_text(
            "Host offline\n  HostName 192.0.2.43\n  User configured\n  Port 22\n",
            encoding="utf-8",
        )
        hosts = json.loads(run_tssh([
            "-F", str(config), "-o", "User=overridden", "-o", "Port=2200", "--list-hosts",
        ], isolated_env))
        assert [(host["Alias"], host["Host"], host["User"], host["Port"])
                for host in hosts] == [("offline", "192.0.2.43", "overridden", "2200")]

    @pytest.mark.verify
    def test_empty_config_has_no_hosts(self, tmp_path, isolated_env):
        config = tmp_path / "empty_config"
        config.write_text("# no configured hosts\n", encoding="utf-8")
        assert json.loads(run_tssh(["-F", str(config), "--list-hosts"], isolated_env)) == []
