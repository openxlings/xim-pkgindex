"""Complete Casdoor payload and offline, caller-owned instance acceptance."""
from html.parser import HTMLParser
import json
import os
from pathlib import Path
import re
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
    assert_xim_add_succeeds,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xlings_client import XlingsClient
from tests.lib.xpkg_parser import parse_xpkg
from tests.lib.xvm_client import XvmClient

PKG = "casdoor"
PKG_FILE = "pkgs/c/casdoor.lua"
VERSION = "4.33.0"


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    @pytest.mark.parametrize("check", [
        assert_required_fields, assert_valid_spec, assert_valid_type,
        assert_config_registers_package_name, assert_valid_xvm_node_kinds,
    ])
    def test_metadata(self, meta, check):
        check(meta)

    @pytest.mark.static
    def test_identity_and_platforms(self, meta):
        assert meta.name == PKG
        assert meta.spec == "2"
        assert meta.programs == [PKG]
        assert set(meta.platforms) == {"linux", "macosx", "windows"}
        assert meta.has_installed and meta.has_install and meta.has_uninstall
        assert_no_typos(PKG_FILE)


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
    def test_portable_hook_api(self, meta):
        allowed_shared = {"xim.pkgindex.payload", "xim.pkgindex.shell"}
        assert all(name.startswith("xim.libxpkg.") or name in allowed_shared
                   for name in meta.imports)
        assert not re.search(r"\b(?:path\.|os\.(?:host|arch|curdir|exists|execv|files)\(|raise\(|try\s*\{)",
                             meta.raw_content)


class TestIndex:
    @pytest.mark.index
    def test_register(self):
        assert_xim_add_succeeds(PKG_FILE)


@pytest.fixture(scope="module")
def installed_casdoor():
    """Use this index's actual shim and remove both registration and payload."""
    spec = under_test(PKG, VERSION)
    ok, output = XlingsClient.install(spec, timeout=180)
    assert ok, output
    home = Path(xlings_home())
    namespace = spec.split(":", 1)[0]
    root = home / "data" / "xpkgs" / f"{namespace}-x-{PKG}" / VERSION
    subos = os.environ.get("XLINGS_TEST_SUBOS")
    if not subos:
        subos = "current" if (home / "subos" / "current").exists() else "default"
    exe = "casdoor.exe" if os.name == "nt" else "casdoor"
    shim = home / "subos" / subos / "bin" / exe
    try:
        assert (root / exe).is_file(), f"missing payload: {root / exe}"
        assert shim.is_file(), f"missing subos shim: {shim}"
        yield root, shim
    finally:
        ok, output = XlingsClient.remove(spec)
        assert ok, output
        assert not shim.exists() and not shim.is_symlink(), f"leaked shim: {shim}"
        assert not root.exists(), f"leaked payload: {root}"
        assert not XvmClient.is_registered(PKG), "leaked xvm registration"


class FrontendAssets(HTMLParser):
    def __init__(self):
        super().__init__()
        self.paths = set()

    def handle_starttag(self, tag, attrs):
        for key, value in attrs:
            if key in {"src", "href"} and value and value.lstrip("/").startswith("assets/"):
                self.paths.add(value.lstrip("/"))


def run_casdoor(shim, cwd, *args, env=None):
    result = subprocess.run(
        [str(shim), *args], cwd=cwd, env=env,
        capture_output=True, text=True, encoding="utf-8", timeout=45,
    )
    assert result.returncode == 0, result.stdout + result.stderr
    return result.stdout + result.stderr


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_complete_distribution_without_instance_state(self, installed_casdoor):
        root, _ = installed_casdoor
        for name in ("LICENSE", "ee/LICENSE", "conf/app.conf", "web/build/index.html"):
            assert (root / name).is_file(), f"missing upstream asset: {name}"
        assets = FrontendAssets()
        assets.feed((root / "web/build/index.html").read_text(encoding="utf-8"))
        assert any(path.endswith(".js") for path in assets.paths), "missing frontend entrypoint"
        for path in assets.paths:
            assert (root / "web/build" / path).is_file(), f"missing frontend asset: {path}"
        for name in ("logs", "tmp", "files", "casdoor.db"):
            assert not (root / name).exists(), f"installation initialized runtime state: {name}"
        assert XvmClient.is_registered(PKG)


class TestVerify:
    @pytest.mark.verify
    def test_help_without_configuration_or_server(self, installed_casdoor, tmp_path):
        _, shim = installed_casdoor
        output = run_casdoor(shim, tmp_path, "-help")
        assert "-config" in output and "-export" in output and "-exportPath" in output
        assert not list(tmp_path.iterdir()), "help initialized instance state"

    @pytest.mark.verify
    def test_export_community_database_in_owned_instance(self, installed_casdoor, tmp_path):
        """Exercise SQLite/schema/default identity/export without listening or a key."""
        root, shim = installed_casdoor
        conf = tmp_path / "conf"
        conf.mkdir()
        config = conf / "app.conf"
        database = tmp_path / "casdoor.db"
        text = (root / "conf/app.conf").read_text(encoding="utf-8")
        settings = {
            "driverName": "sqlite",
            "dataSourceName": database.as_posix(),
            "dbName": "casdoor",
            "runmode": "prod",
        }
        for key, value in settings.items():
            text, replacements = re.subn(rf"(?m)^{key}\s*=.*$", f"{key} = {value}", text)
            assert replacements == 1, f"upstream sample changed: {key}"
        config.write_text(text, encoding="utf-8")
        exported = tmp_path / "export.json"
        env = {**os.environ, **settings, "initAdminPassword": "xpkg-test-only-not-for-production"}
        run_casdoor(shim, tmp_path, "-config", str(config), "-export", "-exportPath", str(exported), env=env)
        data = json.loads(exported.read_text(encoding="utf-8"))
        assert database.read_bytes().startswith(b"SQLite format 3\0")
        assert any(org["name"] == "built-in" for org in data["organizations"])
        assert any(app["name"] == "app-built-in" for app in data["applications"])
        assert any(user["owner"] == "built-in" and user["name"] == "admin" for user in data["users"])
        for name in ("logs", "tmp", "files", "casdoor.db", "export.json"):
            assert not (root / name).exists(), f"runtime data leaked into package: {name}"
